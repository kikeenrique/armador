//
//  DocsServeCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs-serve` — serve the merged DocC archive on `localhost:$PORT` (default 8000) until
//  Ctrl+C. The server program, the port and the lines are ArmadorCore (``DocsServeInvocation``);
//  this command moves to the repo root, refuses (exit 1) when there is no merged archive yet, and
//  runs the server, which inherits the terminal's Ctrl+C. It needs no Xcode.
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
