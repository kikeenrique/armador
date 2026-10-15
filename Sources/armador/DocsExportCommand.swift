//
//  DocsExportCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs-export [/base-path]` — turn the merged DocC archive into a static site under
//  `documentation/docc/site`, hosted under the base path (`/` by default). The argv is ArmadorCore
//  (``DocsExportInvocation``); this command moves to the repo root, resolves the pinned Xcode,
//  replaces the site and runs docc. docc's output is not shown unless it fails, and a failure exits
//  with docc's code. The mise task depends on `docs`, which rebuilds the archive first.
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
