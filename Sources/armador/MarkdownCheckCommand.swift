//
//  MarkdownCheckCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador markdown-check` — the I/O around ArmadorCore's `MarkdownSpanCheck`, which finds the
/// Markdown Xcode's preview renders wrongly. Findings print raw as `<file>:<line>: <message>`, the
/// format editors and greps read (specs/build-and-commands.md § Style, docs, housekeeping).
struct MarkdownCheckCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "markdown-check",
        abstract: "Find inline spans Xcode's Markdown preview breaks (default: every tracked *.md file)."
    )

    @Argument(help: "Files, or directories whose *.md files are read, relative to the repo root.")
    var paths: [String] = []

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ markdown-check: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        do {
            let files = try await paths.isEmpty ? trackedFiles() : MarkdownSpanCheckFiles.files(in: paths)
            try check(files)
        } catch let error as MarkdownSpanCheckError {
            ArmadorLog.diagnostics.error("\(error.message)")
            throw ExitCode(error.exitCode)
        }
    }

    /// Checks every file, printing each finding, then the summary; findings exit 1.
    private func check(_ files: [String]) throws {
        var total = 0
        var filesWithFindings = 0
        for file in files {
            guard let data = FileManager.default.contents(atPath: file),
                  let text = String(bytes: data, encoding: .utf8) else {
                throw MarkdownSpanCheckError.unreadable(file)
            }
            let findings = MarkdownSpanCheck.findings(in: text, isDocC: MarkdownSpanCheck.isDocC(path: file))
            if !findings.isEmpty {
                filesWithFindings += 1
            }
            for line in MarkdownSpanCheck.reportLines(file: file, findings: findings) {
                print(line)
            }
            total += findings.count
        }
        let summary = MarkdownSpanCheck.summary(findings: total, filesWithFindings: filesWithFindings, files: files.count)
        ArmadorLog.output.info("\(summary.joined(separator: "\n"))")
        if total > 0 {
            throw ExitCode(1)
        }
    }

    /// Every tracked `*.md` file, as `git ls-files` lists them.
    private func trackedFiles() async throws(MarkdownSpanCheckError) -> [String] {
        do {
            let output = try await Shell.run("git",
                                             MarkdownSpanCheckFiles.gitArguments,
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
