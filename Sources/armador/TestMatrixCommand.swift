//
//  TestMatrixCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-matrix [--check]` — measure which tests exist, which platforms each compiles for
//  and which plans run it, from the test sources, the Tuist helpers, the checked-in test plans and
//  `mise.toml` — never a test run — and write the generated sections of
//  `documentation/reference/test-matrix.md`. The measurement and the rendering are ArmadorCore
//  (`TestMatrix`, `TestMatrixDocument`, `MarkdownGeneratedSections`); this command is the I/O around
//  them.
//
//  Every platform guard that keeps a test off a platform must carry a `// Platform scope (<class>):
//  <why>` comment, and the measurement fails, naming file:line, when one does not — in both modes,
//  before anything is written. `--check` writes nothing: it fails when a generated section is missing,
//  differs from a fresh measurement, or holds anything but its banner and generated content.
//  `mise run code-style-check` runs it, so a test added, moved or re-guarded without regenerating the
//  page goes red.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct TestMatrixCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-matrix",
        abstract: "Measure the tests from the tree into reference/test-matrix.md's generated sections (--check verifies)."
    )

    @Flag(name: .long, help: "Write nothing; fail when the page's generated sections differ from a fresh measurement.")
    var check: Bool = false

    @Option(name: .long, help: "The page whose generated sections are written, relative to the repo root.")
    var document: String = "documentation/reference/test-matrix.md"

    @Option(name: .long, help: "The directory holding one directory per module, relative to the repo root.")
    var projects: String = "Projects"

    @Option(name: .long, help: "The Tuist helpers that declare the test targets, relative to the repo root.")
    var manifests: String = "Tuist/ProjectDescriptionHelpers"

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root
        let sources = try testSources(root: root)
        let matrix = try TestMatrix(sources: sources.texts,
                                    manifests: swiftFiles(in: root.appendingPathComponent(manifests), prefix: manifests),
                                    plans: plans(root: root),
                                    miseToml: String(contentsOf: root.appendingPathComponent("mise.toml"), encoding: .utf8),
                                    referenceImages: sources.images)
        guard matrix.problems.isEmpty else {
            for problem in matrix.problems {
                ArmadorLog.diagnostics.error("✗ \(problem)")
            }
            ArmadorLog.diagnostics.error("✗ test matrix: \(matrix.problems.count) problem(s) — nothing written")
            throw ExitCode(1)
        }
        let url = root.appendingPathComponent(document)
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

    /// Every Swift file under each module's test directories, and every `.png` under their
    /// `__Snapshots__` directories, by repo-relative path.
    private func testSources(root: URL) throws -> (texts: [String: String], images: [String]) {
        let directory = root.appendingPathComponent(projects)
        var texts: [String: String] = [:]
        var images: [String] = []
        let modules = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { !$0.hasPrefix(".") }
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

    /// Every Swift file directly in `directory`, keyed `<prefix>/<name>`.
    private func swiftFiles(in directory: URL, prefix: String) throws -> [String: String] {
        var files: [String: String] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) where name.hasSuffix(".swift") {
            files["\(prefix)/\(name)"] = try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
        }
        return files
    }

    /// Every `*.xctestplan` at the repository root, by plan name.
    private func plans(root: URL) throws -> [String: String] {
        var plans: [String: String] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: root.path) where name.hasSuffix(".xctestplan") {
            plans[String(name.dropLast(".xctestplan".count))] = try String(contentsOf: root.appendingPathComponent(name),
                                                                           encoding: .utf8)
        }
        return plans
    }
}
