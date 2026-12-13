//
//  DocsExportCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador docs-export` — the merged DocC archive as a static site under `documentation/docc/site`;
//  the argv is ArmadorCore's `DocsExportInvocation` (specs/docc-documentation.md).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct DocsExportCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "docs-export",
        abstract: "Export the merged DocC archive as a static site: [/base-path] (default /)."
    )

    @Argument(parsing: .allUnrecognized, help: "The hosting base path (default /).")
    var arguments: [String] = []

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ docs-export: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let (_, environment) = try ToolchainEnvironment.resolve()
        if (try? FileManager.default.attributesOfItem(atPath: DocsLayout.site)) != nil {
            try FileManager.default.removeItem(atPath: DocsLayout.site)
        }
        let basePath = DocsExportInvocation.basePath(arguments)
        do {
            try await Shell.run("xcrun",
                                DocsExportInvocation.transformArguments(basePath: basePath),
                                environment: environment,
                                stream: false)
        } catch let error as CommandError {
            FileHandle.standardError.write(Data(error.output.utf8))
            ArmadorLog.diagnostics.error("✗ docc process-archive failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
        for line in DocsExportInvocation.doneLines {
            ArmadorLog.output.info("\(line)")
        }
    }
}
