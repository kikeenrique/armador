//
//  MachineCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
        abstract: "Print this host's shape; verify the toolchain pin (Xcode + simulator runtime) and the generated files."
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

    func run() async throws {
        let environment = ProcessInfo.processInfo.environment
        let shape = MachineShape.current(environment: environment, maxWorkers: maxWorkers)
        if json {
            // `--json` is for a program to read: a raw `print`, never the logger's timestamped lines.
            try print(shape.jsonReport())
        } else {
            ArmadorLog.output.info("\(shape.humanReadable)")
        }

        guard !noPinCheck else {
            return
        }
        // Every name armador derives (workspace, schemes, artifacts) comes from this one variable; a
        // lane that ran without it would build a placeholder app's names and fail far from the cause.
        guard AppIdentity.isConfigured(environment: environment) else {
            throw ValidationError("""
            \(AppIdentity.nameVariable) is not set, so armador does not know which app it works for — \
            set it in mise.toml [env] to the Tuist project's name, as in <name>.xcworkspace.
            """)
        }
        // A malformed `BUILD_ENV` would otherwise throw only at the first `tuist` or `xcodebuild`
        // launch, minutes into a lane; like `APP_NAME`, it is read from `[env]` alone, so it is
        // checked before the toolchain is asked anything.
        if let problem = BuildEnvironment.problem(environment: environment) {
            throw ValidationError(problem.description)
        }
        // The runtimes required below follow `APP_PLATFORMS`; a malformed list would otherwise surface
        // only in the command that reads it.
        if let problem = AppPlatforms.problem(environment: environment) {
            throw ValidationError(problem.description)
        }
        try await verifyToolchainPin(environment: environment)
        // The way of working and the shared tasks are generated from the pinned armador; a run on
        // hand-edited or stale copies would follow rules and tasks that no version wrote.
        try SupportCheckCommand.requireCurrent()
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

        // By absolute path: through PATH this would verify whichever xcodebuild the shell found.
        let xcodebuild = "\(developerDirectory.path)/\(DeveloperDirectory.probeRelativePath)"
        let versionOutput = try await Shell.run(xcodebuild,
                                                ["-version"],
                                                environment: developerDirectory.environmentOverride,
                                                echo: false,
                                                stream: false)

        let missingRuntimes = try await missingRuntimeHeadings(pinnedRuntimeVersion: pins.runtimeVersion,
                                                               developerDirectory: developerDirectory)

        let failures = ToolchainPinCheck.failures(
            pins: pins,
            reportedXcodeVersion: ToolchainPinCheck.xcodeVersion(fromVersionOutput: versionOutput),
            developerDirectory: developerDirectory.path,
            missingRuntimeHeadings: missingRuntimes,
            serviceSelectedXcodeVersion: serviceXcode?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let report = ToolchainPinCheck.report(failures,
                                              pins: pins,
                                              developerDirectory: developerDirectory.path)
        ArmadorLog.diagnostics.log(level: failures.isEmpty ? .info : .error, "\(report)")
        guard failures.isEmpty else {
            throw ExitCode(5)
        }
    }

    /// The `simctl list runtimes` headings with no runtime at the pinned version under this Xcode.
    ///
    /// Every simulator platform of the app (`APP_PLATFORMS`) is required: each runtime is fatal to its own
    /// lanes, and finding it missing here costs one `simctl list` instead of a build.
    private func missingRuntimeHeadings(pinnedRuntimeVersion: String,
                                        developerDirectory: DeveloperDirectory) async throws -> [String] {
        let headings = try ToolchainPinCheck.runtimeHeadings(for: AppPlatforms.resolved())
        guard !pinnedRuntimeVersion.isEmpty, !headings.isEmpty else {
            return []
        }
        let runtimes = try await Shell.run("xcrun",
                                           ["simctl", "list", "runtimes", "available"],
                                           environment: developerDirectory.environmentOverride,
                                           echo: false,
                                           stream: false)
        return headings.filter { heading in
            SimulatorList.runtimeIdentifier(heading: heading,
                                            osVersion: pinnedRuntimeVersion,
                                            inRuntimesOutput: runtimes) == nil
        }
    }
}
