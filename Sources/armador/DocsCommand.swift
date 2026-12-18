//
//  DocsCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador docs` — builds the merged DocC archive, or with `--check` judges the catalogs with warnings
/// as errors, the gate GitHub's push lane runs (specs/docc-documentation.md).
///
/// The arguments are read by hand (`DocsOptions`), so an unknown `--` flag is ignored, never refused.
/// The diagram and modules-graph renders are the mise task's `depends`, not this command's.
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
        let isPackage = ProjectKind.detect(root: root) == .swiftPackage
        if isPackage, !options.check {
            try CheckFailure.stop([DocsPackageModules.buildStopLine])
        }
        if options.clean {
            ArmadorLog.output.info("Cleaning...")
            for path in DocsLayout.cleanedPaths {
                try Self.remove(path)
            }
        }

        let start = Date()
        if isPackage {
            ArmadorLog.output.info("\(DocsCheckInvocation.headline(moduleFilter: options.moduleFilter))")
            try await checkPackage(moduleFilter: options.moduleFilter, root: root, environment: environment)
            ArmadorLog.output.info("\(DocsLayout.completedLine(seconds: Self.seconds(since: start)))")
            return
        }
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

    /// Exits 1 unless `xcrun --find docc` finds one.
    private func requireDocc(environment: [String: String]) async throws {
        let found = try? await Shell.run("xcrun", ["--find", "docc"], environment: environment, echo: false, stream: false)
        guard let found, !found.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            ArmadorLog.diagnostics.error("docc not found. Ensure Xcode is installed.")
            throw ExitCode(1)
        }
    }
}
