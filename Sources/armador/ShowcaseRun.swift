//
//  ShowcaseRun.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// One canvas of `armador showcase`: prepare the device, run the Showcase flow through `armador test`,
/// export its screenshots, and write the capture run.
struct ShowcaseRun {
    let canvas: ShowcaseCanvas
    let date: String
    /// The system appearance a canvas that is pinned gets for the run (`ShowcaseCanvas.pinsAppearance`).
    let appearance: ShowcaseAppearance
    /// Whether the run folder gets the native captures rather than @1x ones.
    let native: Bool
    let route: XcodebuildRoute

    /// The label the run's files are written under, the Duo's `--device` suffix included.
    private var label: String {
        ShowcaseFlowInvocation.resultLabel(for: canvas)
    }

    func perform() async throws {
        let (developerDirectory, baseEnvironment) = try ToolchainEnvironment.resolve()
        // The canvas's device replaces the canonical one for this run only: `armador test` reads the
        // device from the process environment, so the overrides are set here and restored after.
        let overrides = try ShowcaseSimulatorEnvironment.overrides(for: canvas, environment: baseEnvironment)
        let previous = overrides.keys.reduce(into: [String: String?]()) { saved, key in
            saved[key] = ProcessInfo.processInfo.environment[key]
        }
        TestProcessVariables.apply(overrides.mapValues { Optional($0) })
        defer { TestProcessVariables.apply(previous) }
        let environment = baseEnvironment.merging(overrides) { _, override in override }
        let toolchain = developerDirectory.environmentOverride

        var udid: String?
        let device: String
        // The flow sets the Duo's hinge itself, from the display `--device` names
        // (`ShowcaseFlowInvocation`); armador only records which one it asked for.
        let pose = canvas.duoDisplay.map { "\($0) display active, set by the flow with `XCUIDevice.hinge`" }
        if canvas.runsOnSimulator {
            let booted = try await AppRunFlow.bootSimulator(platform: canvas.platform,
                                                            environment: environment,
                                                            developerDirectory: developerDirectory)
            udid = booted
            let target = try SimulatorList.target(for: canvas.platform, environment: environment)
            device = "\(target.deviceType), \(target.heading) \(target.osVersion)"
            // The device is not erased (it is the owner's, not a lane's), so an instance left running by
            // `run-ios` is ended first: XCUITest fails a launch whose predecessor it cannot terminate.
            for app in try FactsAccess.facts().apps(ofScheme: ReleaseConfig.scheme, platform: canvas.platform) {
                guard let bundleID = app.bundleId else {
                    continue
                }
                _ = try? await Shell.run("xcrun",
                                         ["simctl", "terminate", booted, bundleID],
                                         environment: toolchain,
                                         echo: false)
            }
            if canvas.overridesStatusBar {
                for call in ShowcaseStatusBar.overrideCalls(udid: booted) {
                    try await Shell.run("xcrun", ["simctl", "status_bar"] + call, environment: toolchain)
                }
            }
            // A device keeps the appearance it was last given, so it is pinned every run, and left so.
            if canvas.pinsAppearance {
                try await Shell.run("xcrun",
                                    ["simctl", "ui"] + appearance.simctlUIArguments(udid: booted),
                                    environment: toolchain)
            }
        } else {
            device = "this Mac, \(ProcessInfo.processInfo.operatingSystemVersionString)"
            try await ShowcaseMacWarmUp.perform(route: route,
                                                environment: environment,
                                                developerDirectory: developerDirectory)
        }

        // A red flow still leaves the states it reached in the bundle, so its failure is rethrown only
        // after the run folder is written. A flow that never started leaves an earlier run's bundle on
        // disk; the run record, read on both sides of the flow, tells the two apart.
        let layout = ReleaseLayout.fromEnvironment()
        let records = TestRunRecordStore(buildDir: layout.buildDir)
        let recordBefore = records.record(label: label)
        var flowFailure: (any Error)?
        do {
            try await TestCommand.parse(ShowcaseFlowInvocation.testArguments(for: canvas, route: route)).run()
        } catch {
            flowFailure = error
        }
        if let udid, canvas.overridesStatusBar {
            _ = try? await Shell.run("xcrun", ["simctl", "status_bar", udid, "clear"], environment: toolchain)
        }

        let bundle = TestInvocation.resultBundleURL(label: label, buildDir: layout.buildDir)
        let decision = ShowcaseExportDecision.decide(recordBefore: recordBefore,
                                                     recordAfter: records.record(label: label),
                                                     bundleExists: FileManager.default.fileExists(atPath: bundle.path))
        if let skipLine = decision.skipLine(for: canvas) {
            ArmadorLog.diagnostics.warning("⚠︎ \(skipLine)")
            throw flowFailure ?? ValidationError(skipLine)
        }
        let screenshots = try await exportScreenshots(from: bundle, layout: layout, toolchain: toolchain)
        let capture = ShowcaseCapture(canvas: canvas, date: date)
        // The committed pictures are @1x unless `--native` asks otherwise; the export keeps the native.
        let hostScale = await MainActor.run { ShowcaseImageScaler.hostBackingScale }
        let scale = canvas.pictureDivisor(native: native, hostScale: hostScale)
        try write(capture: capture,
                  screenshots: screenshots,
                  device: device,
                  pose: pose,
                  scale: scale)
        ArmadorLog.output.info("✓ showcase \(canvas.rawValue): \(screenshots.count) state(s) → \(capture.directory)")
        if let flowFailure {
            throw flowFailure
        }
        try checkShapes(of: screenshots, in: capture, scale: scale)
    }

    /// Fails the canvas when a written picture is not the canvas's shape — the turn never reached the
    /// app — and warns when only its size differs from the default model's, which a different
    /// `SIM_DEVICE_TYPE_*` model explains. The folder is written first, so the wrong picture can be seen.
    private func checkShapes(of screenshots: [ShowcaseScreenshot], in capture: ShowcaseCapture, scale: Int) throws {
        guard let atOneX = canvas.pictureSize else {
            return
        }
        // A `--native` run (scale 1) wrote the device's own pixels, compared in points like a 1x picture:
        // a capture may be a pixel short of a whole point (`ShowcasePictureSize.downscaled(by:)`).
        let factor = scale > 1 ? 1 : (canvas.screenScale ?? 1)
        let directory = ReleaseLayout.fromEnvironment().root.appendingPathComponent(capture.screenshotsDirectory)
        var wrongShape: [String] = []
        for screenshot in screenshots {
            guard let size = ShowcaseImageScaler.pixelSize(of: directory.appendingPathComponent(screenshot.fileName)) else {
                continue
            }
            if size.orientation != atOneX.orientation {
                wrongShape.append("\(screenshot.state) is \(size)")
            } else if size.downscaled(by: factor) != atOneX {
                ArmadorLog.diagnostics.warning("""
                ⚠︎ \(screenshot.state) is \(size), not the default model's \(atOneX) points at \(factor)x
                """)
            }
        }
        guard wrongShape.isEmpty else {
            throw ValidationError("""
            \(canvas.rawValue) wants \(atOneX.orientation.rawValue) pictures, but \(wrongShape.joined(separator: ", "))
            """)
        }
    }

    /// Exports the bundle's attachments and returns the state screenshots among them. Throws when there
    /// are none: a run folder with no picture would only hide that the flow never reached a state.
    private func exportScreenshots(from bundle: URL,
                                   layout: ReleaseLayout,
                                   toolchain: [String: String]) async throws -> [ShowcaseScreenshot] {
        let exportDirectory = exportDirectory(layout: layout)
        try? FileManager.default.removeItem(at: exportDirectory)
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        try await Shell.run("xcrun",
                            [
                                "xcresulttool",
                                "export",
                                "attachments",
                                "--path",
                                bundle.path,
                                "--output-path",
                                exportDirectory.path
                            ],
                            environment: toolchain,
                            stream: false)
        let manifest = try Data(contentsOf: exportDirectory.appendingPathComponent("manifest.json"))
        let screenshots = try ShowcaseAttachmentManifest.screenshots(fromManifest: manifest)
        guard !screenshots.isEmpty else {
            throw ValidationError("no state screenshot in \(bundle.path) — the flow reached no state")
        }
        return screenshots
    }

    /// The run folder: `screenshots/NN-state.png` with each dimension divided by `scale` (replacing the
    /// canvas's previous run), its README, and the row in the Capture Index.
    private func write(capture: ShowcaseCapture,
                       screenshots: [ShowcaseScreenshot],
                       device: String,
                       pose: String?,
                       scale: Int) throws {
        let root = ReleaseLayout.fromEnvironment().root
        let fileManager = FileManager.default
        let screenshotsDirectory = root.appendingPathComponent(capture.screenshotsDirectory)
        try? fileManager.removeItem(at: screenshotsDirectory)
        try fileManager.createDirectory(at: screenshotsDirectory, withIntermediateDirectories: true)
        let exported = exportDirectory(layout: ReleaseLayout.fromEnvironment())
        for screenshot in screenshots {
            try ShowcaseImageScaler.writeDownscaled(from: exported.appendingPathComponent(screenshot.exportedFileName),
                                                    to: screenshotsDirectory.appendingPathComponent(screenshot.fileName),
                                                    scale: scale)
        }

        let readme = ShowcaseReadme(capture: capture,
                                    device: device,
                                    pose: pose,
                                    appearance: appearance,
                                    native: native,
                                    screenshots: screenshots)
        try readme.text.write(to: root.appendingPathComponent(capture.directory).appendingPathComponent("README.md"),
                              atomically: true,
                              encoding: .utf8)

        let indexURL = root.appendingPathComponent(ShowcaseCapture.capturesDirectory).appendingPathComponent("README.md")
        let index = try String(contentsOf: indexURL, encoding: .utf8)
        let row = ShowcaseCaptureIndex.row(for: capture, screenshotCount: screenshots.count, device: device)
        guard let updated = ShowcaseCaptureIndex.upsert(row: row, for: capture, in: index) else {
            throw ValidationError("\(indexURL.path) has no Capture Index table to add the run to")
        }
        if updated != index {
            try updated.write(to: indexURL, atomically: true, encoding: .utf8)
        }
    }

    /// Where the result bundle's attachments are exported: `build/<label>-attachments/`.
    private func exportDirectory(layout: ReleaseLayout) -> URL {
        layout.buildDir.appendingPathComponent("\(label)-attachments")
    }
}
