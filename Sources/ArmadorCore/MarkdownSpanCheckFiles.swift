//
//  MarkdownSpanCheckFiles.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  What `markdown-check` reads: with no argument, every tracked `*.md` file (`git ls-files -z -- '*.md'`,
//  run by the command); otherwise each file argument as given and each directory argument as the
//  `*.md` files beneath it, sorted, joined to the argument with one `/`. A listed path with no file
//  behind it is skipped when the texts are read.
//

import Foundation

/// The files `markdown-check` reads.
public enum MarkdownSpanCheckFiles {
    /// The `git` arguments that list the tracked Markdown files, NUL-separated.
    public static let gitArguments = ["ls-files", "-z", "--", "*.md"]

    /// The `git` arguments that list the tracked Markdown files `code-style-check` reads: every one but the
    /// roadmap's archive, which is frozen, so a finding there could not be corrected.
    public static let livingPagesGitArguments = gitArguments + [":(exclude)documentation/roadmap/archive"]

    /// The paths in `git ls-files -z`'s output.
    public static func tracked(gitOutput: String) -> [String] {
        gitOutput.split(separator: "\0").map(String.init)
    }

    /// A file argument as given; a directory argument as the `*.md` files beneath it.
    public static func files(in arguments: [String],
                             fileManager: FileManager = .default) throws(MarkdownSpanCheckError) -> [String] {
        var files: [String] = []
        for argument in arguments {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: argument, isDirectory: &isDirectory) else {
                throw .noSuchFile(argument)
            }
            guard isDirectory.boolValue else {
                files.append(argument)
                continue
            }
            let base = argument.hasSuffix("/") ? String(argument.dropLast()) : argument
            let found = (fileManager.enumerator(atPath: base)?.allObjects as? [String] ?? [])
                .filter { $0.hasSuffix(".md") }
                .sorted()
                .map { "\(base)/\($0)" }
            files.append(contentsOf: found)
        }
        return files
    }

    /// Each file's text, in order. A path with nothing behind it is dropped: `git ls-files` still lists
    /// a tracked file whose deletion is not yet staged (as `roadmap rotate` leaves one), and a file
    /// that is not there has nothing to check. A file that is there but is not UTF-8 throws.
    public static func texts(of files: [String],
                             fileManager: FileManager = .default) throws(MarkdownSpanCheckError)
        -> [(path: String, text: String)] {
        var texts: [(path: String, text: String)] = []
        for file in files where fileManager.fileExists(atPath: file) {
            guard let data = fileManager.contents(atPath: file),
                  let text = String(bytes: data, encoding: .utf8) else {
                throw .unreadable(file)
            }
            texts.append((path: file, text: text))
        }
        return texts
    }
}
