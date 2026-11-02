//
//  ShowcaseRun.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
    /// The simulator's system appearance for the run; the host Mac keeps its own.
    let appearance: ShowcaseAppearance
    /// Whether the run folder gets the native captures rather than @1x ones.
    let native: Bool
    let route: XcodebuildRoute

    private var label: String {
        ShowcaseFlowInvocation.label(for: canvas)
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
        var pose: String?
        if canvas.platform == .macOS {
            device = "this Mac, \(ProcessInfo.processInfo.operatingSystemVersionString)"
            try await ShowcaseMacWarmUp.perform(route: route,
                                                environment: environment,
                                                developerDirectory: developerDirectory)
        } else {
            let booted = try await AppRunFlow.bootSimulator(platform: canvas.platform,
                                                            environment: environment,
                                                            developerDirectory: developerDirectory)
            udid = booted
            let target = try SimulatorList.target(for: canvas.platform, environment: environment)
            device = "\(target.deviceType), \(target.heading) \(target.osVersion)"
            let bundleID = try AppLocator.bundleIdentifier(forScheme: ReleaseConfig.scheme,
                                                           explicit: nil,
                                                           environment: environment)
            if let hinge = canvas.hingePose {
                pose = try await setPose(hinge, udid: booted)
            }
            if canvas.display.turnsBeforeLaunch, let orientation = canvas.orientation {
                try await turn(to: orientation, udid: booted, bundleID: bundleID, toolchain: toolchain)
            }
            // The device is not erased (it is the owner's, not a lane's), so an instance left running by
            // `run-ios` is ended first: XCUITest fails a launch whose predecessor it cannot terminate.
            _ = try? await Shell.run("xcrun",
                                     ["simctl", "terminate", booted, bundleID],
                                     environment: toolchain,
                                     echo: false)
            try await Shell.run("xcrun",
                                [
                                    "simctl",
                                    "status_bar",
                                    booted,
                                    "override",
                                    "--time",
                                    "9:41",
                                    "--batteryState",
                                    "charged",
                                    "--batteryLevel",
                                    "100",
                                    "--cellularBars",
                                    "4",
                                    "--wifiBars",
                                    "3"
                                ],
                                environment: toolchain)
            // A device keeps the appearance it was last given, so it is pinned every run, and left so.
            try await Shell.run("xcrun",
                                ["simctl", "ui"] + appearance.simctlUIArguments(udid: booted),
                                environment: toolchain)
        }

        // A red flow still leaves the states it reached in the bundle, so the export runs either way
        // and the failure is rethrown after the run folder is written.
        var flowFailure: (any Error)?
        do {
            try await TestCommand.parse(ShowcaseFlowInvocation.testArguments(for: canvas, route: route)).run()
        } catch {
            flowFailure = error
        }
        if let udid {
            _ = try? await Shell.run("xcrun", ["simctl", "status_bar", udid, "clear"], environment: toolchain)
        }

        let layout = ReleaseLayout.fromEnvironment()
        let screenshots = try await exportScreenshots(layout: layout, toolchain: toolchain)
        let capture = ShowcaseCapture(canvas: canvas, date: date)
        // The committed pictures are @1x unless `--native` asks otherwise; the export keeps the native.
        var scale = 1
        if !native {
            if let deviceScale = canvas.screenScale {
                scale = deviceScale
            } else {
                scale = await MainActor.run { ShowcaseImageScaler.hostBackingScale }
            }
        }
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

    /// Turns the active display with `axe rotate` and confirms it with `axe posture --json`, as
    /// ``setPose(_:udid:)`` confirms the fold.
    ///
    /// The app is in the foreground while AXe turns the display: the Duo cover's home screen is
    /// portrait-only, so with only the home screen up AXe finds no orientation that rotates the cover.
    /// The device keeps the orientation after the caller ends the app, and the flow's own launch comes
    /// up in it. A launch that fails (the app not yet installed) is left to the turn's own confirmation.
    private func turn(to orientation: ShowcaseOrientation,
                      udid: String,
                      bundleID: String,
                      toolchain: [String: String]) async throws {
        _ = try? await Shell.run("xcrun", ["simctl", "launch", udid, bundleID], environment: toolchain, echo: false)
        // `simctl launch` returns with the process started, before its scene is in the foreground; a
        // turn sent earlier meets the home screen and fails on the cover.
        try await Task.sleep(for: .seconds(3))
        try await Shell.run("axe", ["rotate", orientation.axeRotation, "--udid", udid])
        let json = try await Shell.run("axe",
                                       ["posture", "--udid", udid, "--json"],
                                       echo: false,
                                       stream: false,
                                       mergeStandardError: false)
        let posture = try ShowcasePosture.decode(json)
        guard posture.matches(orientation) else {
            throw ValidationError("""
            the turn did not take: after `axe rotate \(orientation.axeRotation)` the active display's \
            interface is '\(posture.activeDisplay.interfaceOrientation ?? "unreported")'
            """)
        }
        ArmadorLog.output.info("✓ orientation: \(posture.activeDisplay.role) display \(orientation.rawValue)")
    }

    /// Fails the canvas when a written picture is not the canvas's shape — the turn never reached the
    /// app — and warns when only its size differs from the default model's, which a different
    /// `SIM_DEVICE_TYPE_*` model explains. The folder is written first, so the wrong picture can be seen.
    private func checkShapes(of screenshots: [ShowcaseScreenshot], in capture: ShowcaseCapture, scale: Int) throws {
        guard let atOneX = canvas.pictureSize else {
            return
        }
        // A `--native` run (scale 1) wrote the device's own pixels: the 1x size times its screen scale.
        let factor = scale > 1 ? 1 : (canvas.screenScale ?? 1)
        let expected = ShowcasePictureSize(width: atOneX.width * factor, height: atOneX.height * factor)
        let directory = ReleaseLayout.fromEnvironment().root.appendingPathComponent(capture.screenshotsDirectory)
        var wrongShape: [String] = []
        for screenshot in screenshots {
            guard let size = ShowcaseImageScaler.pixelSize(of: directory.appendingPathComponent(screenshot.fileName)) else {
                continue
            }
            if size.orientation != expected.orientation {
                wrongShape.append("\(screenshot.state) is \(size)")
            } else if size != expected {
                ArmadorLog.diagnostics.warning("⚠︎ \(screenshot.state) is \(size), not the default model's \(expected)")
            }
        }
        guard wrongShape.isEmpty else {
            throw ValidationError("""
            \(canvas.rawValue) wants \(expected.orientation.rawValue) pictures, but \(wrongShape.joined(separator: ", "))
            """)
        }
    }

    /// Sets the fold with `axe hinge` and confirms it with `axe posture --json`: the display the pose
    /// must leave active has to be the active one. Returns the README's pose line.
    private func setPose(_ pose: ShowcaseHingePose, udid: String) async throws -> String {
        try await Shell.run("axe", ["hinge", pose.axeSubcommand, "--udid", udid])
        let json = try await Shell.run("axe",
                                       ["posture", "--udid", udid, "--json"],
                                       echo: false,
                                       stream: false,
                                       mergeStandardError: false)
        let posture = try ShowcasePosture.decode(json)
        guard posture.matches(pose) else {
            throw ValidationError("""
            the fold did not take: after `axe hinge \(pose.axeSubcommand)` the active display is \
            '\(posture.activeDisplay.role)', not '\(pose.activeDisplayRole)'
            """)
        }
        let angle = posture.hingeAngle.map { " at \(Int($0.rounded()))°" } ?? ""
        ArmadorLog.output.info("✓ pose: \(pose.rawValue) — \(posture.activeDisplay.role) display active\(angle)")
        return "\(pose.rawValue), \(posture.activeDisplay.role) display active\(angle)"
    }

    /// Exports the run's attachments and returns the state screenshots among them. Throws when there
    /// are none: a run folder with no picture would only hide that the flow never reached a state.
    private func exportScreenshots(layout: ReleaseLayout,
                                   toolchain: [String: String]) async throws -> [ShowcaseScreenshot] {
        let bundle = TestInvocation.resultBundleURL(label: label, buildDir: layout.buildDir)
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

    /// The run folder: `screenshots/NN-state.png` with each dimension divided by `scale` (replacing a
    /// previous run's of the same day), its README, and the row in the Capture Index.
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
                                    appearance: canvas.platform == .macOS ? nil : appearance,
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

    /// Where the result bundle's attachments are exported: `build/Showcase-<canvas>-attachments/`.
    private func exportDirectory(layout: ReleaseLayout) -> URL {
        layout.buildDir.appendingPathComponent("\(label)-attachments")
    }
}
