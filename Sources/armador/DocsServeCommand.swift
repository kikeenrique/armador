//
//  DocsServeCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador docs-serve` — serves the merged DocC archive locally until Ctrl+C, which the server
//  inherits from the terminal (`DocsServeInvocation`). It needs no Xcode.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct DocsServeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "docs-serve",
        abstract: "Preview the merged DocC archive on localhost:$PORT (default 8000)."
    )

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ docs-serve: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: DocsLayout.mergedArchive, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            ArmadorLog.diagnostics.error("\(DocsServeInvocation.missingArchiveMessage)")
            throw ExitCode(1)
        }
        let port = DocsServeInvocation.port(environment: ProcessInfo.processInfo.environment)
        for line in DocsServeInvocation.startLines(port: port) {
            ArmadorLog.output.info("\(line)")
        }
        do {
            try await Shell.run("python3",
                                DocsServeInvocation.pythonArguments(archive: DocsLayout.mergedArchive, port: port),
                                echo: false,
                                mergeStandardError: false)
        } catch let error as CommandError {
            throw ExitCode(error.exitCode)
        }
    }
}
