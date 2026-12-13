//
//  XcodePinCommand.swift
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

/// `armador xcode-pin` — resolves `XCODE_VERSION` once, at `mise install`, and writes `DEVELOPER_DIR`
/// into the untracked `.env.local` (specs/build-and-commands.md § The Xcode pin: `xcode-pin` and
/// `xcode-locate`).
///
/// Install time, because the value moves only when the pin or an Xcode does, both `mise install`
/// events. It skips `ToolchainEnvironment.resolve()`, which requires the very value this produces. The
/// postinstall hook runs it from the project root, which is what makes the relative `.env.local` the
/// repo's own.
struct XcodePinCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "xcode-pin",
        abstract: "Resolve XCODE_VERSION to a developer directory and write DEVELOPER_DIR into .env.local."
    )

    /// The per-machine file `mise.toml` `[env] _.file` loads, relative to the project root the hook
    /// runs in.
    static let envLocalName = ".env.local"

    func run() throws {
        let environment = ProcessInfo.processInfo.environment
        let versionVariable = DeveloperDirectory.versionVariableName
        guard let version = environment[versionVariable]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !version.isEmpty else {
            throw ValidationError("""
            \(versionVariable) is not set. `armador xcode-pin` runs from mise.toml [hooks] postinstall, \
            where [env] provides the pin; run it as `mise install` rather than directly.
            """)
        }
        let developerDirectory: String
        do {
            developerDirectory = try XcodeInstallations.developerDirectory(version: version)
        } catch let error as XcodeInstallationsError {
            ArmadorLog.diagnostics.error("\(error.description)")
            throw ExitCode(1)
        }
        let path = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(Self.envLocalName)
        let existing = try? String(contentsOf: path, encoding: .utf8)
        let updated = EnvLocalPin.updated(contents: existing, developerDirectory: developerDirectory)
        try updated.write(to: path, atomically: true, encoding: .utf8)
        ArmadorLog.output.info("""
        ✓ \(EnvLocalPin.variableName) pinned: \(developerDirectory) (Xcode \(version)) → \(Self.envLocalName)
        """)
    }
}
