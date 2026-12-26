//
//  MachineCommand.swift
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

/// `armador machine` — this host's shape, then the toolchain-pin tripwire.
///
/// The pin check lives here because this command runs first in every CI lane: a pin the host does not
/// match fails in seconds with both values named, instead of surfacing later as drifted snapshot
/// references (specs/build-and-commands.md § Style, docs, housekeeping; testing-strategy.md § Pin CI
/// Xcode).
struct MachineCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "machine",
        abstract: "Print this host's shape; verify the toolchain pin (Xcode + simulator runtime), the style tools' "
            + "versions and the generated files."
    )

    @Flag(name: .long, help: "Emit the stable JSON shape instead of aligned key: value lines.")
    var json: Bool = false

    /// The same option `armador test` carries, so "what cap would this lane get?" can be asked for a
    /// lane that overrides it without starting a test run.
    @Option(name: .customLong("max-workers"),
            help: "Report the cap as if `armador test --max-workers <n>` had been passed.")
    var maxWorkers: Int?

    /// The Xcode version a CI service selected through its own key (Codemagic's `environment.xcode:`),
    /// a duplicate of the pin that mise cannot derive; checking it reds the lane at its first step when
    /// the two drift. GitHub has no such key and passes nothing.
    @Option(name: .customLong("service-xcode"),
            help: "Xcode version a CI service selected through its own key; checked against XCODE_VERSION.")
    var serviceXcode: String?

    /// For a host that deliberately has no toolchain. No lane may pass it: its Xcode would be unverified.
    @Flag(name: .customLong("no-pin-check"), help: "Print the shape only, without verifying the toolchain pin.")
    var noPinCheck: Bool = false

    /// This Mac's crash-dialog mode; nil off macOS, or after a warning when `defaults` failed for another
    /// reason than the key being unset, the default.
    static func crashReporterDialog() async -> CrashReporterDialogSetting? {
        #if os(macOS)
            let exitCode: Int32
            let output: String
            do {
                output = try await Shell.run("defaults",
                                             ["read", "com.apple.CrashReporter", "DialogType"],
                                             echo: false,
                                             stream: false)
                exitCode = 0
            } catch let error as CommandError {
                exitCode = error.exitCode
                output = error.output
            } catch {
                ArmadorLog.diagnostics.warning("⚠︎ crash dialogs: `defaults read` could not run: \(error)")
                return nil
            }
            if let setting = CrashReporterDialogSetting(defaultsExitCode: exitCode, output: output) {
                return setting
            }
            ArmadorLog.diagnostics.warning("\(CrashReporterDialogSetting.readFailureLine(exitCode: exitCode, output: output))")
            return nil
        #else
            return nil
        #endif
    }

    /// What `tuist version` prints, nil when it cannot run or prints no version; a missing Tuist is a
    /// failed check, not a crash of the whole report.
    static func tuistVersion() async -> String? {
        guard let output = try? await Shell.run("tuist", ["version"], echo: false, stream: false) else {
            return nil
        }
        return TuistVersionFloor.version(fromOutput: output)
    }

    /// Reports the SwiftFormat and SwiftLint on `PATH` against the versions armador names, on stderr like
    /// the toolchain pin, and returns whether both hold.
    private static func reportStyleTools() async -> Bool {
        let failures = await StyleToolProbe.failures()
        guard failures.isEmpty else {
            ArmadorLog.diagnostics.error("\(failures.map(\.line).joined(separator: "\n"))")
            return false
        }
        let versions = StyleTool.allCases.map { "\($0.name) \($0.version)" }.joined(separator: ", ")
        ArmadorLog.diagnostics.info("✓ style tools: \(versions)")
        return true
    }

    func run() async throws {
        let environment = ProcessInfo.processInfo.environment
        var shape = MachineShape.current(environment: environment, maxWorkers: maxWorkers)
        shape.crashReporterDialog = await Self.crashReporterDialog()
        if json {
            // `--json` is for a program to read: a raw `print`, never the logger's timestamped lines.
            try print(shape.jsonReport())
        } else {
            ArmadorLog.output.info("\(shape.humanReadable)")
            if let dialog = shape.crashReporterDialog {
                if dialog.showsBackgroundCrashes {
                    ArmadorLog.diagnostics.warning("\(dialog.line)")
                } else {
                    ArmadorLog.output.info("\(dialog.line)")
                }
            }
        }

        guard !noPinCheck else {
            return
        }
        // Every name armador derives (workspace, schemes, artifacts) comes from the gathered facts. A
        // missing or stale file is reported, not fatal: `machine` runs before `generate` on a fresh
        // checkout, and the runtimes below then fall back to those of the placeholder's platforms.
        let isPackage = ProjectKind.detect(root: ReleaseLayout.fromEnvironment().root) == .swiftPackage
        do {
            let context = try AppContextStore.require()
            if isPackage {
                ArmadorLog.output.info("✓ gathered facts: Swift package \(context.name)")
            } else {
                let platforms = context.platforms.map(\.rawValue).joined(separator: " ")
                ArmadorLog.output.info("✓ gathered facts: default scheme \(context.name) (\(platforms))")
            }
        } catch let error as GeneratedFactsError {
            for line in error.lines {
                ArmadorLog.diagnostics.warning("\(line)")
            }
        }
        let styleToolsHold = await Self.reportStyleTools()
        if isPackage {
            ArmadorLog.output.info("\(SwiftPackageGuard.machineSkippedLine)")
        } else {
            try await verifyToolchainPin(environment: environment)
        }
        // After the toolchain's own report, so that one run lists every pin to correct.
        guard styleToolsHold else {
            throw ExitCode(5)
        }
        // The way of working and the shared tasks are generated from the pinned armador; a run on
        // hand-edited or stale copies would follow rules and tasks that no version wrote.
        let generated = try SupportCheckCommand.requireCurrent()
        ArmadorLog.diagnostics.info("\(SupportSync.passLine(generated))")
    }

    /// Checks `XCODE_VERSION` / `SIM_OS_VERSION` against the toolchain that answers and exits 5 on any
    /// drift. The report goes to stderr so `--json` stays machine-readable on stdout.
    private func verifyToolchainPin(environment: [String: String]) async throws {
        let developerDirectory = try DeveloperDirectory.required(environment: environment)
        guard let pinnedXcodeVersion = developerDirectory.xcodeVersion else {
            throw ValidationError("""
            \(DeveloperDirectory.versionVariableName) is not set, so the pin cannot be verified — \
            armador runs under `mise run` / `mise exec`, which sets it from mise.toml [env].
            """)
        }
        let pins = ToolchainPinCheck.Pins(
            xcodeVersion: pinnedXcodeVersion,
            runtimeVersion: environment["SIM_OS_VERSION"]?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        )

        let versionOutput = try await XcodePinGate.versionOutput(of: developerDirectory)

        let runtimes = try await availableRuntimes(developerDirectory: developerDirectory)
        let missingRuntimes = missingRuntimeHeadings(pinnedRuntimeVersion: pins.runtimeVersion, runtimes: runtimes)

        var failures = ToolchainPinCheck.failures(
            pins: pins,
            reportedXcodeVersion: ToolchainPinCheck.xcodeVersion(fromVersionOutput: versionOutput),
            developerDirectory: developerDirectory.path,
            missingRuntimeHeadings: missingRuntimes,
            serviceSelectedXcodeVersion: serviceXcode?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        failures += ownRuntimeFailures(environment: environment, runtimes: runtimes, xcodeVersion: pins.xcodeVersion)
        let tuistVersion = await Self.tuistVersion()
        if let failure = TuistVersionFloor.failure(found: tuistVersion) {
            failures.append(failure)
        } else if let tuistVersion {
            ArmadorLog.diagnostics.info("✓ tuist \(tuistVersion) (lowest supported \(TuistVersionFloor.lowest))")
        }
        let report = ToolchainPinCheck.report(failures,
                                              pins: pins,
                                              developerDirectory: developerDirectory.path)
        ArmadorLog.diagnostics.log(level: failures.isEmpty ? .info : .error, "\(report)")
        guard failures.isEmpty else {
            throw ExitCode(5)
        }
    }

    /// `simctl list runtimes available` under this Xcode; empty when the app tests on no simulator, so
    /// a Mac-only app asks nothing.
    private func availableRuntimes(developerDirectory: DeveloperDirectory) async throws -> String {
        guard !AppPlatforms.simulatorPlatforms(AppPlatforms.tested).isEmpty else {
            return ""
        }
        return try await Shell.run("xcrun",
                                   ["simctl", "list", "runtimes", "available"],
                                   environment: developerDirectory.environmentOverride,
                                   echo: false,
                                   stream: false)
    }

    /// The drifts of the runtimes pinned by a variable of their own (`SIM_OS_VERSION_WATCHOS`,
    /// `SIM_OS_VERSION_TVOS`), for the platforms the app tests on.
    private func ownRuntimeFailures(environment: [String: String],
                                    runtimes: String,
                                    xcodeVersion: String) -> [ToolchainPinCheck.Failure] {
        ToolchainPinCheck.ownRuntimePins(for: AppPlatforms.tested).compactMap { pin in
            let version = environment[pin.variable]?.trimmingCharacters(in: .whitespacesAndNewlines)
            let installed = version.map {
                SimulatorList.runtimeIdentifier(heading: pin.heading, osVersion: $0, inRuntimesOutput: runtimes) != nil
            } ?? false
            return ToolchainPinCheck.ownRuntimeFailure(pin: pin,
                                                       version: version,
                                                       installed: installed,
                                                       xcodeVersion: xcodeVersion)
        }
    }

    /// The `simctl list runtimes` headings with no runtime at the pinned version under this Xcode.
    ///
    /// Every simulator platform the app tests on is required (the default scheme's and the tests
    /// scheme's, ``AppContext/testedPlatforms``): each runtime is fatal to its own lanes, and finding it
    /// missing here costs one `simctl list` instead of a build.
    private func missingRuntimeHeadings(pinnedRuntimeVersion: String, runtimes: String) -> [String] {
        let headings = ToolchainPinCheck.runtimeHeadings(for: AppPlatforms.tested)
        guard !pinnedRuntimeVersion.isEmpty, !headings.isEmpty else {
            return []
        }
        return headings.filter { heading in
            SimulatorList.runtimeIdentifier(heading: heading,
                                            osVersion: pinnedRuntimeVersion,
                                            inRuntimesOutput: runtimes) == nil
        }
    }
}
