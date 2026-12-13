//
//  TuistTeam.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// The signing team handed to every `tuist` armador starts as `TUIST_DEVELOPMENT_TEAM`
/// (``TuistTeamEnvironment``), installed in ``TuistLaunchEnvironment`` so ``Shell`` adds it at launch.
enum TuistTeam {
    /// Installs the resolver for a command that loads the gathered facts: the app's name is theirs, and
    /// nothing is read until a `tuist` starts, so a command that runs none never opens the developer's
    /// file.
    static func installFromFacts() {
        TuistLaunchEnvironment.install {
            try additions(app: AppContextStore.require().name)
        }
    }

    /// Resolves the team of the app named `app` now and installs it for the `tuist` launches that
    /// follow; a developer file that does not read stops the command with its message.
    static func install(app: String) throws {
        let resolved = try additions(app: app)
        TuistLaunchEnvironment.install { resolved }
    }

    /// The variables a `tuist` launch adds for the app named `app`, from this process's environment and
    /// the developer's file. The value never reaches a log line: ``Shell`` echoes arguments only.
    private static func additions(app: String) throws -> [String: String] {
        let environment = ProcessInfo.processInfo.environment
        let file = try ReleaseConfig.developerFile(environment: environment).file
        return TuistTeamEnvironment.additions(environment: environment, file: file, app: app)
    }
}
