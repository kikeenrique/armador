//
//  TestMatrixCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador test-matrix` — the I/O around ArmadorCore's `TestMatrix`: measures the tests from the tree,
/// never a run, into `test-matrix.md`'s generated sections, and fails on a platform guard without its
/// `Platform scope` comment before anything is written (specs/build-and-commands.md § Style, docs,
/// housekeeping).
struct TestMatrixCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-matrix",
        abstract: "Measure the tests from the tree into reference/test-matrix.md's generated sections (--check verifies)."
    )

    @Flag(name: .long, help: "Write nothing; fail when the page's generated sections differ from a fresh measurement.")
    var check: Bool = false

    @Option(name: .long, help: "The page whose generated sections are written, relative to the repo root or absolute.")
    var document: String = "documentation/reference/test-matrix.md"

    @Option(name: .long, help: """
    The directory holding one directory per module, relative to the repo root or absolute, inside the \
    repository (default: the one the gathered facts give).
    """)
    var projects: String?

    @Option(name: .long, help: """
    The Tuist helpers that declare the test targets, relative to the repo root or absolute, inside the \
    repository (default: ProjectDescriptionHelpers in the Tuist/ folder found from the gathered Tuist \
    folder upward).
    """)
    var manifests: String?

    /// `path` from the repository root. A folder outside the repository, or the repository itself, is
    /// refused: the text starts every path the measurement names, which must hold on another machine.
    private static func fromRoot(_ path: String, option: String, root: URL) throws -> String {
        guard let folder = RepositoryPath.fromRoot(path, root: root), !folder.isEmpty else {
            throw ValidationError("\(option) (\(path)) must be a folder inside the repository")
        }
        return folder
    }

    /// The modules folder `--projects` names, from the repository root; nil when it is not typed.
    func typedProjects(root: URL) throws -> String? {
        try projects.map { try Self.fromRoot($0, option: "--projects", root: root) }
    }

    /// The helpers folder `--manifests` names, from the repository root; nil when it is not typed.
    func typedManifests(root: URL) throws -> String? {
        try manifests.map { try Self.fromRoot($0, option: "--manifests", root: root) }
    }

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root
        let typed = try (projects: typedProjects(root: root), manifests: typedManifests(root: root))
        let context = try FactsAccess.require()
        let manifestPaths = try FactsAccess.manifestPaths(root: root)
        let manifests = typed.manifests ?? manifestPaths.helpersFolder
        let projects = typed.projects ?? context.modulesDirectory
        guard let modules = try TestTreeFiles.modules(in: root.appendingPathComponent(projects)) else {
            for line in TestMatrix.missingModulesDirectoryLines(modulesDirectory: projects, isDirectory: false) ?? [] {
                ArmadorLog.diagnostics.error("\(line)")
            }
            throw ExitCode(1)
        }
        let platforms = context.testMatrixPlatforms
        let sources = try testSources(root: root, projects: projects, modules: modules.keys.sorted())
        let matrix = try TestMatrix(sources: sources.texts,
                                    manifests: TestTreeFiles.swiftFiles(under: manifests, of: root),
                                    plans: plans(root: root, manifests: manifestPaths),
                                    miseToml: String(contentsOf: root.appendingPathComponent("mise.toml"), encoding: .utf8),
                                    referenceImages: sources.images,
                                    modulesDirectory: projects,
                                    platforms: platforms,
                                    targets: FactsAccess.facts().allTargets)
        guard matrix.problems.isEmpty else {
            for problem in matrix.problems {
                ArmadorLog.diagnostics.error("✗ \(problem)")
            }
            ArmadorLog.diagnostics.error("✗ test matrix: \(matrix.problems.count) problem(s) — nothing written")
            throw ExitCode(1)
        }
        let url = RepositoryPath.url(document, root: root)
        guard FileManager.default.fileExists(atPath: url.path) else {
            for line in TestMatrixDocument.missingPageLines(path: document) {
                ArmadorLog.diagnostics.error("\(line)")
            }
            throw ExitCode(1)
        }
        let text = try String(contentsOf: url, encoding: .utf8)
        let writer = MarkdownGeneratedSections(banner: MarkdownGeneratedSections.banner(command: TestMatrixDocument.command))
        let sections = TestMatrixDocument(matrix: matrix).sections
        let problems = check ? writer.check(sections, in: text) : try write(sections, with: writer, into: text, at: url)
        guard problems.isEmpty else {
            for problem in problems {
                ArmadorLog.diagnostics.error("✗ \(document) \(problem)")
            }
            if check {
                ArmadorLog.diagnostics.error("✗ regenerate it: \(TestMatrixDocument.command)")
            }
            throw ExitCode(1)
        }
        let verb = check ? "match a fresh measurement" : "written"
        ArmadorLog.output.info(
            "✓ test matrix: \(matrix.tests.count) tests in \(matrix.scans.count) files; \(sections.count) sections of \(document) \(verb)"
        )
    }

    /// Write `sections` into the page at `url` when they changed; returns what stopped a section.
    private func write(_ sections: [MarkdownGeneratedSections.Section],
                       with writer: MarkdownGeneratedSections,
                       into text: String,
                       at url: URL) throws -> [MarkdownSectionProblem] {
        let result = writer.write(sections, into: text)
        guard result.problems.isEmpty else {
            return result.problems
        }
        if result.text != text {
            try result.text.write(to: url, atomically: true, encoding: .utf8)
        }
        return []
    }

    /// Every Swift file under each of `modules`' test directories, and every `.png` under their
    /// `__Snapshots__` directories, by repo-relative path.
    private func testSources(root: URL, projects: String, modules: [String]) throws
        -> (texts: [String: String], images: [String]) {
        var texts: [String: String] = [:]
        var images: [String] = []
        for module in modules {
            for kind in TestKind.allCases {
                let prefix = "\(projects)/\(module)/\(kind.directory)"
                let kindDirectory = root.appendingPathComponent(prefix)
                let paths = FileManager.default.enumerator(atPath: kindDirectory.path)?.compactMap { $0 as? String } ?? []
                for path in paths {
                    if path.hasSuffix(".swift") {
                        texts["\(prefix)/\(path)"] = try String(contentsOf: kindDirectory.appendingPathComponent(path),
                                                                encoding: .utf8)
                    } else if path.hasSuffix(".png"), path.hasPrefix("__Snapshots__/") {
                        images.append("\(prefix)/\(path)")
                    }
                }
            }
        }
        return (texts, images)
    }

    /// Every test plan a generated scheme names, read where the scheme places it, and every other
    /// `*.xctestplan` in the Tuist folder (the repository root when the manifests sit there), by plan name
    /// (``TestPlanLocation``).
    private func plans(root: URL, manifests: TuistManifestPaths) throws -> [String: String] {
        var plans: [String: String] = [:]
        for (name, path) in try TestPlanLocation.paths(facts: FactsAccess.facts()) {
            let url = root.appendingPathComponent(path)
            if FileManager.default.fileExists(atPath: url.path) {
                plans[name] = try String(contentsOf: url, encoding: .utf8)
            }
        }
        let folder = WorkspaceLocation.directoryURL(in: root, directory: manifests.tuistDirectory)
        for file in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
            if let name = TestPlanLocation.name(of: file), plans[name] == nil {
                plans[name] = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
            }
        }
        return plans
    }
}
