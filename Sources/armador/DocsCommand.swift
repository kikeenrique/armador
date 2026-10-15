//
//  DocsCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs [--articles-only] [--clean] [--check [Module]]` — build the merged DocC archive of
//  every module with a catalog, or (`--check`) judge the catalogs with warnings as errors: the gate
//  GitHub's push lane runs. The arguments are read by hand, as the shell task did (``DocsOptions``):
//  an unknown `--` flag is ignored, never refused.
//
//  This command moves to the repo root (every path is relative to it), resolves the pinned Xcode, and
//  requires `docc` before anything else, as the task did. `--clean` deletes first; then `--check`
//  (`DocsCommand+Check.swift`) or a build (`DocsCommand+Build.swift`) runs, and the run ends with
//  its duration. Exit 1 for a missing docc, a failed check or a failed full docbuild; a failed
//  `docc merge` exits with docc's code. The diagram and modules-graph renders the task depends on
//  are the mise task's `depends`, not this command's.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct DocsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "docs",
        abstract: "Build the merged DocC archive, or --check every catalog (or one module) with warnings as errors."
    )

    @Argument(parsing: .allUnrecognized, help: "--articles-only, --clean, --check, and the module --check judges.")
    var arguments: [String] = []

    /// `rm -rf path`: removes it when it exists (a symbolic link is removed as the link).
    static func remove(_ path: String) throws {
        let manager = FileManager.default
        if (try? manager.attributesOfItem(atPath: path)) != nil {
            try manager.removeItem(atPath: path)
        }
    }

    /// Whole seconds since `start`.
    static func seconds(since start: Date) -> Int {
        Int(Date().timeIntervalSince(start))
    }

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ docs: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let (_, environment) = try ToolchainEnvironment.resolve()
        try await requireDocc(environment: environment)

        let options = DocsOptions.parse(arguments)
        if options.clean {
            ArmadorLog.output.info("Cleaning...")
            for path in DocsLayout.cleanedPaths {
                try Self.remove(path)
            }
        }

        let start = Date()
        if options.check {
            ArmadorLog.output.info("\(DocsCheckInvocation.headline(moduleFilter: options.moduleFilter))")
            try await check(moduleFilter: options.moduleFilter, root: root, environment: environment)
            ArmadorLog.output.info("\(DocsLayout.completedLine(seconds: Self.seconds(since: start)))")
            return
        }

        ArmadorLog.output.info("\(DocsBuildInvocation.headline(articlesOnly: options.articlesOnly))")
        if options.articlesOnly {
            try await buildArticlesOnly(root: root, environment: environment)
        } else {
            try await buildFull(root: root, environment: environment)
        }
        ArmadorLog.output.info("\(DocsLayout.completedLine(seconds: Self.seconds(since: start)))")
        ArmadorLog.output.info("\(DocsBuildInvocation.serveHintLine)")
    }

    /// Exits 1 unless `xcrun` finds a `docc` (the task's `xcrun --find docc`).
    private func requireDocc(environment: [String: String]) async throws {
        let found = try? await Shell.run("xcrun", ["--find", "docc"], environment: environment, echo: false, stream: false)
        guard let found, !found.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            ArmadorLog.diagnostics.error("docc not found. Ensure Xcode is installed.")
            throw ExitCode(1)
        }
    }
}
