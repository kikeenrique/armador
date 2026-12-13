//
//  XcodePinGate.swift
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

/// The Xcode half of `armador machine`'s pin check, run first by the commands that build or sign a
/// release (`archive`, `export`, `release-all`): an archive from an Xcode other than the pinned one
/// would ship a build nobody tested, so the mismatch stops the command, exit 5, with `machine`'s message
/// (``ToolchainPinCheck/xcodeFailure(pinnedXcodeVersion:versionOutput:developerDirectory:)``).
enum XcodePinGate {
    /// Checks the Xcode under `DEVELOPER_DIR` against `XCODE_VERSION` and stops on a mismatch. Without
    /// a pin it checks nothing, so a run outside `mise` behaves as before.
    static func require(environment: [String: String] = ProcessInfo.processInfo.environment) async throws {
        let pinned = environment[DeveloperDirectory.versionVariableName]?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !pinned.isEmpty else {
            return
        }
        let developerDirectory = try DeveloperDirectory.required(environment: environment)
        ArmadorLog.diagnostics.info("▶ xcode: \(developerDirectory.attribution)")
        let output = try await versionOutput(of: developerDirectory)
        guard let failure = ToolchainPinCheck.xcodeFailure(pinnedXcodeVersion: pinned,
                                                           versionOutput: output,
                                                           developerDirectory: developerDirectory.path) else {
            return
        }
        let report = ToolchainPinCheck.report([failure],
                                              pins: ToolchainPinCheck.Pins(xcodeVersion: pinned, runtimeVersion: ""),
                                              developerDirectory: developerDirectory.path)
        ArmadorLog.diagnostics.error("\(report)")
        throw ExitCode(5)
    }

    /// What `xcodebuild -version` prints for `developerDirectory`, run by absolute path: through `PATH`
    /// it would answer for whichever xcodebuild the shell found.
    static func versionOutput(of developerDirectory: DeveloperDirectory) async throws -> String {
        try await Shell.run("\(developerDirectory.path)/\(DeveloperDirectory.probeRelativePath)",
                            ["-version"],
                            environment: developerDirectory.environmentOverride,
                            echo: false,
                            stream: false)
    }
}
