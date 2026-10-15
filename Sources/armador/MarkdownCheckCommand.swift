//
//  MarkdownCheckCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador markdown-check [paths…]` — find the Markdown Xcode's preview renders wrongly: a span open
//  at a line end before an indented line, a code span holding a backtick or nothing, an unmatched
//  delimiter or backtick run, and the `indent` / `marker` list shapes. With no path, every tracked
//  `*.md` file (`git ls-files`); a directory means the `*.md` files under it. The check is ArmadorCore
//  (`MarkdownSpanCheck`); this command moves to the repo root (paths are relative to it, as in the
//  shell task's `cd`), reads the files and prints.
//
//  Each finding prints raw, as `<file>:<line>: <message>` and the source line indented below it — the
//  format editors and greps read; the closing summary is a timestamped status line. Exit 1 on any
//  finding, 2 when a path is missing, a file is not UTF-8 or git cannot list the files.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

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
