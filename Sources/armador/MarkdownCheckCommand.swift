//
//  MarkdownCheckCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador markdown-check` — the I/O around ArmadorCore's two Markdown passes: `MarkdownSpanCheck`,
/// which finds the Markdown Xcode's preview renders wrongly, and `MarkdownLinkCheck`, which finds
/// relative links to a path git does not track. Findings print raw as `<file>:<line>: <message>`, the
/// format editors and greps read (specs/build-and-commands.md § Style, docs, housekeeping).
struct MarkdownCheckCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "markdown-check",
        abstract: "Find inline spans Xcode's Markdown preview breaks and dead relative links " +
            "(default: every tracked *.md file)."
    )

    @Argument(help: "Files, or directories whose *.md files are read, from the repo root or absolute inside it.")
    var paths: [String] = []

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ markdown-check: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        do {
            let files = try await paths.isEmpty
                ? gitListed(MarkdownSpanCheckFiles.gitArguments)
                : MarkdownSpanCheckFiles.files(in: rootedPaths(root: root))
            let tracked = try await gitListed(MarkdownTrackedPaths.gitArguments)
                .filter { FileManager.default.fileExists(atPath: $0) }
            try check(files, linkable: MarkdownTrackedPaths(files: tracked))
        } catch let error as MarkdownSpanCheckError {
            ArmadorLog.diagnostics.error("\(error.message)")
            throw ExitCode(error.exitCode)
        }
    }

    /// The typed paths from the repository's `root`, as git lists files: a link is resolved against those, so
    /// an absolute path left as typed would have every relative link of its file called dead.
    func rootedPaths(root: URL) throws -> [String] {
        try paths.map { path in
            guard let rooted = RepositoryPath.fromRoot(path, root: root) else {
                throw ValidationError("\(path) is outside the repository, and only its tracked files are checked")
            }
            return rooted.isEmpty ? "." : rooted
        }
    }

    /// Runs both passes over every file that exists, printing each finding, then each pass's
    /// summary; a finding in either pass ends the run on a line that says it failed, and exits 1.
    private func check(_ files: [String], linkable: MarkdownTrackedPaths) throws {
        let texts = try MarkdownSpanCheckFiles.texts(of: files)
        let spans = report(texts) { file, text in
            MarkdownSpanCheck.findings(in: text, isDocC: MarkdownSpanCheck.isDocC(path: file))
        }
        let spanSummary = MarkdownSpanCheck.summary(findings: spans.findings,
                                                    filesWithFindings: spans.files,
                                                    files: texts.count)
        ArmadorLog.output.info("\(spanSummary.joined(separator: "\n"))")
        let links = report(texts) { file, text in
            MarkdownLinkCheck.findings(path: file, text: text) { linkable.contains($0) }
        }
        let linkSummary = MarkdownLinkCheck.summary(findings: links.findings,
                                                    filesWithFindings: links.files,
                                                    files: texts.count)
        ArmadorLog.output.info("\(linkSummary.joined(separator: "\n"))")
        if let failure = MarkdownLinkCheck.closingFailure(spanFindings: spans.findings, deadLinks: links.findings) {
            ArmadorLog.output.info("\(failure)")
            throw ExitCode(1)
        }
    }

    /// Prints one pass's findings over `texts`; returns how many it found and in how many files.
    private func report(_ texts: [(path: String, text: String)],
                        pass: (String, String) -> [MarkdownFinding]) -> (findings: Int, files: Int) {
        var total = 0
        var filesWithFindings = 0
        for (file, text) in texts {
            let findings = pass(file, text)
            if !findings.isEmpty {
                filesWithFindings += 1
            }
            for line in MarkdownSpanCheck.reportLines(file: file, findings: findings) {
                print(line)
            }
            total += findings.count
        }
        return (total, filesWithFindings)
    }

    /// The paths `git` lists for `arguments` (an `ls-files -z` invocation).
    private func gitListed(_ arguments: [String]) async throws(MarkdownSpanCheckError) -> [String] {
        do {
            let output = try await Shell.run("git",
                                             arguments,
                                             echo: false,
                                             stream: false,
                                             mergeStandardError: false)
            return MarkdownSpanCheckFiles.tracked(gitOutput: output)
        } catch let error as CommandError {
            throw .trackedFiles("git ls-files exited \(error.exitCode)")
        } catch {
            throw .trackedFiles("cannot run git ls-files: \(error.localizedDescription)")
        }
    }
}
