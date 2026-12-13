//
//  ConfigShowCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation

/// `armador config [show]` — where the developer's armador file is, whether it exists, and each setting
/// with its source; `--init` writes the template (``DeveloperConfigReport``) and never overwrites.
struct ConfigShowCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "show",
        abstract: "Show the developer's armador settings and where each comes from; --init writes the file."
    )

    @Flag(name: .long, help: "Write a template with every key, empty, when the file is missing; never overwrites.")
    var `init` = false

    func run() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let path = DeveloperConfig.path(environment: environment) else {
            try CheckFailure.stop(["✗ neither XDG_CONFIG_HOME nor HOME is set: the file has no place."])
        }
        if `init` {
            guard !FileManager.default.fileExists(atPath: path) else {
                try CheckFailure.stop(["✗ \(path) exists; armador never overwrites it. Edit it instead."])
            }
            let url = URL(fileURLWithPath: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try Data(DeveloperConfigReport.template.utf8).write(to: url, options: .atomic)
            print("Written: \(path)")
            return
        }
        let file = try ReleaseConfig.developerFile(environment: environment).file
        print("\(path) (\(file == nil ? "missing: `armador config --init` writes it" : "exists"))")
        let app = ConfigCommand.currentApp()
        if let app {
            print("  app: \(app.name) (\(DeveloperConfigSection.app(app.name)) over [general])")
        } else {
            print("  app: none (no current build/armador.json: [general] alone applies)")
        }
        for line in DeveloperConfigReport.lines(environment: environment,
                                                file: file,
                                                app: app?.name,
                                                organizationName: app?.organizationName) {
            print("  \(line)")
        }
    }
}
