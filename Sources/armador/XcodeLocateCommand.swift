//
//  XcodeLocateCommand.swift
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

/// `armador xcode-locate` — prints only the developer directory of the installed Xcode whose version
/// matches in full, on stdout, so a caller can capture it; diagnostics go to stderr.
///
/// The read-only query `xcode-pin` shares; like it, it skips `ToolchainEnvironment.resolve()`, which
/// requires the value this produces (specs/build-and-commands.md § The Xcode pin: `xcode-pin` and
/// `xcode-locate`).
struct XcodeLocateCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "xcode-locate",
        abstract: "Print the developer directory of the installed Xcode with EXACTLY this version (stdout only)."
    )

    @Argument(help: "The CFBundleShortVersionString to match in full, e.g. 27.0 — it does NOT match 27.0.1.")
    var version: String

    func run() throws {
        do {
            // The path is the command's value, captured by a caller: a raw `print`, never the logger.
            try print(XcodeInstallations.developerDirectory(version: version))
        } catch let error as XcodeInstallationsError {
            ArmadorLog.diagnostics.error("\(error.description)")
            throw ExitCode(1)
        }
    }
}
