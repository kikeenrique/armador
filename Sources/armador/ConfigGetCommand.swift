//
//  ConfigGetCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador config get <key>` — one resolved setting of the developer, alone on stdout, so a shell task
/// reads the armador file through it; unset is exit 1 with the reason on stderr.
struct ConfigGetCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "get",
        abstract: "Print one resolved setting of the developer's armador file, nothing else; exit 1 when unset."
    )

    @Argument(help: "The key: team, copyright_owner, copyright_notice, sign_identity or notary_profile.")
    var key: DeveloperSetting

    func run() throws {
        let environment = ProcessInfo.processInfo.environment
        let file = try ReleaseConfig.developerFile(environment: environment).file
        let app = ConfigCommand.currentApp()
        let resolved = DeveloperConfig.resolve(key,
                                               environment: environment,
                                               file: file,
                                               app: app?.name,
                                               organizationName: app?.organizationName)
        if let resolved {
            print(resolved.value)
        } else if key == .copyrightNotice {
            // Unset, the header's licence line follows the repository's licence file, so that line is
            // the value in effect.
            print(CodeStyleLicence.read(root: ReleaseLayout.fromEnvironment().root).line)
        } else {
            let section = key.isArmadorOnly ? "[armador]" : "[general] or [app.<name>]"
            try CheckFailure.stop([
                "✗ \(key.key) is unset: set it in \(DeveloperConfig.displayPath) \(section), or \(key.variable) "
                    + "in the environment."
            ])
        }
    }
}
