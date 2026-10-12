//
//  MachineCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador machine [--json] [--no-pin-check]` — print this host's shape (TC-69) AND verify the
//  branch's toolchain pin before any lane spends a minute (2026-09-19).
//
//  The shape was the original job: the facts were only reachable by starting a test run, which is the
//  wrong place to ask "what machine is this?" — Codemagic hands out two different `mac_mini_m2` sizes
//  under one label, and a CI preamble step answers that for the price of nothing. Every shape read is
//  in-process (`sysctlbyname` / `ProcessInfo`).
//
//  The PIN CHECK was added here for one reason: this command runs FIRST in every lane on both CI
//  services, and a developer runs it by hand. `mise.toml` `[env]` pins `XCODE_VERSION` and
//  `SIM_OS_VERSION` and derives `DEVELOPER_DIR` from the first; this is where those pins are put
//  against what the host actually answers (``ToolchainPinCheck``), so an uncoordinated bump fails in
//  seconds with both values named instead of surfacing later as drifted snapshot references.
//
//  `armador test` still prints its one-line worker rendering before each xcodebuild invocation so the
//  shape correlates with that lane's durations in the same log — same `MachineShape`, same text.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct MachineCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "machine",
        abstract: "Print this host's shape and verify the mise.toml toolchain pin (Xcode + simulator runtime)."
    )

    @Flag(name: .long, help: "Emit the stable JSON shape instead of aligned key: value lines.")
    var json: Bool = false

    /// The same option `armador test` carries, so "what cap would this lane get?" can be asked for a
    /// lane that overrides it without starting a test run. It used to be read from `TEST_MAX_WORKERS`;
    /// that variable was retired on 2026-09-10 and this command reads no environment knob at all.
    @Option(name: .customLong("max-workers"),
            help: "Report the cap as if `armador test --max-workers <n>` had been passed.")
    var maxWorkers: Int?

    /// The Xcode version a CI SERVICE selected through its own key — Codemagic's
    /// `environment.xcode:`, which cannot be derived from mise and is therefore a necessary duplicate
    /// of the pin. The Codemagic step discovers it (`xcodebuild -version` before mise's environment
    /// applies) rather than repeating the literal, so drift between `codemagic.yaml` and `mise.toml`
    /// reds the lane at its first step. GitHub has no such key and passes nothing.
    @Option(name: .customLong("service-xcode"),
            help: "Xcode version a CI service selected through its own key; checked against XCODE_VERSION.")
    var serviceXcode: String?

    /// The escape hatch for a host that deliberately has no toolchain — nothing in the repository
    /// passes it, and no lane may: a lane that skips the check is a lane whose Xcode is unverified.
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
        try await verifyToolchainPin(environment: environment)
    }

    /// Put `XCODE_VERSION` / `SIM_OS_VERSION` against the toolchain that actually answers, and exit
    /// non-zero on any drift. The report goes to stderr so `--json` stays machine-readable on stdout.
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

        // `xcodebuild` is addressed by ABSOLUTE PATH inside the pinned directory, and the directory is
        // exported to it as well: what is being verified is the toolchain at that path, so resolving
        // the binary through PATH would verify whichever xcodebuild the shell happened to find.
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
    /// Both shipped simulator platforms are required: a missing visionOS runtime is exactly as fatal
    /// to the spatial lanes as a missing iOS one is to the rest, and discovering it at the preamble
    /// costs one `simctl list` instead of a whole build.
    private func missingRuntimeHeadings(pinnedRuntimeVersion: String,
                                        developerDirectory: DeveloperDirectory) async throws -> [String] {
        guard !pinnedRuntimeVersion.isEmpty else {
            return []
        }
        let runtimes = try await Shell.run("xcrun",
                                           ["simctl", "list", "runtimes", "available"],
                                           environment: developerDirectory.environmentOverride,
                                           echo: false,
                                           stream: false)
        return ["iOS", "visionOS"].filter { heading in
            SimulatorList.runtimeIdentifier(heading: heading,
                                            osVersion: pinnedRuntimeVersion,
                                            inRuntimesOutput: runtimes) == nil
        }
    }
}
