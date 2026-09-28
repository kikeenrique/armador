//
//  XcodePinCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador xcode-pin` — resolve the `XCODE_VERSION` pin ONCE, at install time, and write the
//  resulting `DEVELOPER_DIR` into the untracked `.env.local`.
//
//  It is called by `mise.toml` `[hooks] postinstall`, right after the hook has built this binary, and
//  it runs with the project root as cwd (mise guarantees that for `preinstall`/`postinstall`), which
//  is what makes the relative `.env.local` below the repo's own file.
//
//  WHY install time rather than every render. Until 2026-09-20 `[env]` derived the value on EVERY
//  mise invocation through an `exec()` template calling `armador xcode-locate`. That is a directory
//  walk plus a process spawn on every `mise run`, every shim, every `mise env` — to recompute a value
//  that changes only when the pin changes or Xcode is moved. Both of those are `mise install` events.
//  So the derivation moved to the install, and `[env] _.file` simply LOADS the answer.
//
//  It is the ONE subcommand besides `xcode-locate` that does NOT go through
//  `ToolchainEnvironment.resolve()`: that preamble REQUIRES `DEVELOPER_DIR`, and this command is what
//  produces it. Running it here would be a cycle, and would refuse to run in precisely the situation
//  the command exists for — a fresh checkout that has no pinned value yet.
//
//  `xcode-locate` stays, unchanged, as the read-only query: same locator, prints and writes nothing.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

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
