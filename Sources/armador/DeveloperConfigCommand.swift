//
//  DeveloperConfigCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador developer-config` — the developer's own `config.toml` (`DeveloperConfig`): where it is, whether
//  it exists, each setting and its source; `--init` writes the template (`DeveloperConfigReport`).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct DeveloperConfigCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "developer-config",
        abstract: "Show the developer's own armador settings and where each comes from; --init writes the file."
    )

    @Flag(name: .long, help: "Write a template with every key, empty, when the file is missing; never overwrites.")
    var `init` = false

    func run() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let path = DeveloperConfig.path(environment: environment) else {
            try CheckFailure.stop(["✗ neither XDG_CONFIG_HOME nor HOME is set: the file has no place."])
        }
        let exists = FileManager.default.fileExists(atPath: path)
        if `init` {
            guard !exists else {
                try CheckFailure.stop(["✗ \(path) exists; armador never overwrites it. Edit it instead."])
            }
            let url = URL(fileURLWithPath: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try Data(DeveloperConfigReport.template.utf8).write(to: url, options: .atomic)
            ArmadorLog.output.info("Written: \(path)")
            return
        }
        // The app's organisation is shown when the gathered facts exist; outside an app it is simply absent.
        let organization = (try? AppContextStore.require())?.organizationName
        let text = exists ? try String(contentsOfFile: path, encoding: .utf8) : nil
        print("\(path) (\(exists ? "exists" : "missing: `armador developer-config --init` writes it"))")
        do {
            for line in try DeveloperConfigReport.lines(environment: environment, fileText: text,
                                                        organizationName: organization) {
                print("  \(line)")
            }
        } catch {
            try CheckFailure.stop([error.message(file: path)])
        }
    }
}
