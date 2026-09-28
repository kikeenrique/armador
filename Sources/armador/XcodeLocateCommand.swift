//
//  XcodeLocateCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador xcode-locate <version>` — print the `Contents/Developer` path of the installed Xcode whose
//  `CFBundleShortVersionString` is EXACTLY that version, and NOTHING ELSE on stdout.
//
//  It is called by `mise.toml` `[env]`, which captures stdout into `DEVELOPER_DIR`; anything else
//  printed there would become part of the path. Diagnostics therefore go to stderr, and a failure
//  exits 1 so the `[env]` render fails loudly with the locator's own message (``XcodeInstallations``
//  for why the lookup is a directory walk, and for the first-render wrinkle).
//
//  It is the ONE subcommand that does NOT go through `ToolchainEnvironment.resolve()`: that preamble
//  REQUIRES `DEVELOPER_DIR`, which is the value this command produces. Running it here would be a
//  cycle — and would refuse to run in exactly the situation the command exists for.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct XcodeLocateCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "xcode-locate",
        abstract: "Print the developer directory of the installed Xcode with EXACTLY this version (stdout only)."
    )

    @Argument(help: "The CFBundleShortVersionString to match in full, e.g. 27.0 — it does NOT match 27.0.1.")
    var version: String

    func run() throws {
        do {
            // The path is the command's VALUE, captured by a caller — a raw `print`, never the logger.
            try print(XcodeInstallations.developerDirectory(version: version))
        } catch let error as XcodeInstallationsError {
            ArmadorLog.diagnostics.error("\(error.description)")
            throw ExitCode(1)
        }
    }
}
