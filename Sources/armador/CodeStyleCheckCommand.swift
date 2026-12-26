//
//  CodeStyleCheckCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador code-style-check` — the whole style gate of a repository in one call, changing no file: the
/// checks armador has as commands of their own, then SwiftFormat and SwiftLint. The parts, their order and
/// each tool's argv are ArmadorCore's `CodeStyleCheckPart` and `CodeStyleCheckInvocation`
/// (specs/build-and-commands.md § Style, docs, housekeeping).
struct CodeStyleCheckCommand: AsyncParsableCommand {
    /// What the parts read, found once.
    private struct Surface {
        let paths: [String]
        let sources: [String]
        let manifests: [String]
        let formatArguments: [String]
    }

    static let configuration = CommandConfiguration(
        commandName: "code-style-check",
        abstract: "Check the style, changing no file: settings, headers, Markdown, board, test matrix, SwiftFormat, SwiftLint.",
        discussion: """
        With no path it reads the paths code-style-fix writes, runs every part even after one fails, and \
        ends with one line per failed part. With paths it runs only the headers, SwiftFormat and SwiftLint, \
        over them, after the check of the two tools' versions.
        """
    )

    @Argument(help: "Paths to check, relative to the repo root (default: those of code-style-fix, and every other part).")
    var paths: [String] = []

    /// The custom rules the app's lint file runs, its own and the shared ones. A file that cannot be read
    /// leaves the shared ones; SwiftLint then fails on it by itself.
    private static func customRules(root: URL) throws -> [String] {
        let shared = try SupportCommandContext.supportDirectory().appendingPathComponent(SupportFiles.swiftlintFileName)
        let own = root.appendingPathComponent(CodeStyleCheckInvocation.swiftLintConfiguration)
        return try SwiftLintConfigCheck.allCustomRuleIds(
            config: SwiftLintConfigFile(contents: (try? String(contentsOf: own, encoding: .utf8)) ?? ""),
            sharedRuleIds: SwiftLintConfigFile(contents: String(contentsOf: shared, encoding: .utf8)).customRuleIds
        )
    }

    private static func checkMarkdown() async throws {
        let output = try await Shell.run("git",
                                         MarkdownSpanCheckFiles.livingPagesGitArguments,
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false)
        let pages = MarkdownSpanCheckFiles.tracked(gitOutput: output)
            .filter { FileManager.default.fileExists(atPath: $0) }
        // With no path the command would read every tracked page, the archive among them.
        guard !pages.isEmpty else {
            return
        }
        try await MarkdownCheckCommand.parse(["--"] + pages).run()
    }

    private static func checkRoadmap(root: URL) throws {
        let warnings = try RoadmapShowCommand.parse([]).report(root: root).warnings
        guard warnings.isEmpty else {
            try CheckFailure.stop(warnings)
        }
    }

    private func surface(root: URL) throws -> Surface {
        let located = try FactsAccess.manifestPaths(root: root)
        let package = try FactsAccess.facts().package
        let surface = try ReleaseConfig.codeStyleSurface(root: root, manifests: located, package: package)
        let paths = CodeStyleFixInvocation.paths(paths, defaults: surface.defaults)
        let files: (sources: [String], manifests: [String])
        do {
            files = try CodeStyleCheckInvocation.lintFiles(in: paths,
                                                           root: root,
                                                           manifests: located,
                                                           package: package,
                                                           nestedPackages: surface.nestedPackages)
        } catch {
            try CheckFailure.stop([error.message])
        }
        let fixArguments = ReleaseConfig.swiftFormatArguments(paths: paths, root: root, manifests: located, package: package)
        return Surface(paths: paths,
                       sources: files.sources,
                       manifests: files.manifests,
                       formatArguments: CodeStyleCheckInvocation.swiftFormatArguments(fixArguments: fixArguments))
    }

    private func check(_ part: CodeStyleCheckPart, surface: Surface, root: URL) async throws {
        switch part {
        case .toolVersions:
            let failures = await StyleToolProbe.failures()
            guard failures.isEmpty else {
                try CheckFailure.stop(failures.map(\.line))
            }
        case .supportFiles:
            try SupportCheckCommand.requireCurrent()
        case .lintConfiguration:
            try await SwiftLintConfigCheckCommand.parse([]).run()
        case .headers:
            try CodeStyleHeadersCommand.parse(["--check"] + surface.paths).run()
        case .markdown:
            try await Self.checkMarkdown()
        case .roadmap:
            try Self.checkRoadmap(root: root)
        case .testMatrix:
            try TestMatrixCommand.parse(["--check"]).run()
        case .format:
            try await Shell.run("swiftformat", surface.formatArguments)
        case .sourceLint:
            // Not echoed: the line would name every file.
            try await Shell.run("swiftlint",
                                CodeStyleCheckInvocation.sourceLintArguments(files: surface.sources),
                                echo: false)
        case .manifestLint:
            let arguments = try CodeStyleCheckInvocation.manifestLintArguments(files: surface.manifests,
                                                                               rules: Self.customRules(root: root))
            try await Shell.run("swiftlint", arguments, echo: false)
        }
    }

    /// Whether `part` passed. A tool or a check that found something has printed it; any other error is
    /// printed here.
    private func passes(_ part: CodeStyleCheckPart, surface: Surface, root: URL) async -> Bool {
        ArmadorLog.output.info("▶ \(part.rawValue)")
        do {
            try await check(part, surface: surface, root: root)
            return true
        } catch is ExitCode {
            return false
        } catch is CommandError {
            return false
        } catch {
            ArmadorLog.diagnostics.error("✗ \(part.rawValue): \(error)")
            return false
        }
    }

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        let fileManager = FileManager.default
        guard fileManager.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ code-style-check: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let missingTools = StyleToolProbe.missing()
        guard missingTools.isEmpty else {
            try CheckFailure.stop(missingTools.map(\.line))
        }
        let surface = try surface(root: root)
        let roadmap = try RoadmapShowCommand.parse([]).directory
        let testMatrix = try TestMatrixCommand.parse([]).document
        let isApp = try FactsAccess.facts().package == nil
        let parts = CodeStyleCheckPart.parts(
            pathsTyped: !paths.isEmpty,
            hasRoadmap: fileManager.fileExists(atPath: root.appendingPathComponent(roadmap).path),
            hasTestMatrix: isApp && fileManager.fileExists(atPath: root.appendingPathComponent(testMatrix).path),
            hasSources: !surface.sources.isEmpty,
            hasManifests: !surface.manifests.isEmpty
        )
        let run = await CodeStyleCheckRun(parts) { await passes($0, surface: surface, root: root) }
        let closing = run.closingLines(pathsTyped: !paths.isEmpty)
        guard run.failed.isEmpty else {
            ArmadorLogStream.write(.standardError, closing.map { $0 + "\n" }.joined())
            throw ExitCode(run.exitCode)
        }
        ArmadorLog.output.info("\(closing.joined(separator: "\n"))")
    }
}
