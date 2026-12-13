//
//  ToolchainEnvironment.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// The one preamble every command that spawns a toolchain child runs first: reads the required
/// `DEVELOPER_DIR` and returns the environment with that Xcode merged in.
///
/// No option and no fallback: armador chooses no Xcode, it runs the branch's pin
/// (specs/build-and-commands.md § The Xcode pin: `xcode-pin` and `xcode-locate`; ADR-0007).
enum ToolchainEnvironment {
    /// The Xcode this run is pinned to, plus the environment to thread onward.
    ///
    /// Announces the Xcode on stderr before anything is spawned, so a log states which toolchain ran.
    static func resolve() throws -> (developerDirectory: DeveloperDirectory, environment: [String: String]) {
        let processEnvironment = ProcessInfo.processInfo.environment
        let developerDirectory = try DeveloperDirectory.required(environment: processEnvironment)
        ArmadorLog.diagnostics.info("▶ xcode: \(developerDirectory.attribution)")
        return (developerDirectory, developerDirectory.merged(into: processEnvironment))
    }
}
