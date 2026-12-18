//
//  DocsCheckLog.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The lines of a `--check` docbuild log that the verdict and its report use.
///
/// A scheme build also doc-builds the module's dependencies, so only the module's own diagnostics
/// count; otherwise a dependency's warning would cascade under every dependent.
public enum DocsCheckLog {
    /// How many `error:` lines and how many final log lines a failed build without module diagnostics
    /// reports.
    public static let reportedLineCount = 20

    /// `module`'s own diagnostics: the ` error: ` / ` warning: ` lines that name a file under
    /// `<modulesDirectory>/<module>/`, made repo-relative, deduplicated and sorted. DocC prints each
    /// issue twice, so the `(in target …)` variant is dropped.
    public static func moduleDiagnostics(in log: String,
                                         module: String,
                                         modulesDirectory: String = ModulesLocation.directory) -> [String] {
        let own = lines(of: log).filter { line in
            isDiagnostic(line) && !line.contains("(in target ") && line.contains("\(modulesDirectory)/\(module)/")
        }
        return sortedUnique(own.map { repoRelative($0, modulesDirectory: modulesDirectory) })
    }

    /// The diagnostics of the module whose folder is the repository-relative `folder` (a Swift package's
    /// target, which sits where its manifest puts it rather than under a modules folder): the
    /// ` error: ` / ` warning: ` lines that name a file under it, from the folder on, deduplicated and
    /// sorted, without the `(in target …)` variant.
    public static func folderDiagnostics(in log: String, folder: String) -> [String] {
        let marker = "/\(folder)/"
        let own = lines(of: log).filter { line in
            isDiagnostic(line) && !line.contains("(in target ") && line.contains(marker)
        }
        return sortedUnique(own.map { line in
            guard let range = line.range(of: marker, options: .backwards) else {
                return line
            }
            return String(line[line.index(after: range.lowerBound)...])
        })
    }

    /// The log's ` error: ` lines, deduplicated, sorted, at most ``reportedLineCount`` — the failing
    /// build step's own errors, which a tail alone does not show.
    public static func errorLines(in log: String) -> [String] {
        Array(sortedUnique(lines(of: log).filter { $0.contains(" error: ") }).prefix(reportedLineCount))
    }

    /// The log's last ``reportedLineCount`` lines, as `tail` prints them.
    public static func tail(of log: String) -> [String] {
        Array(lines(of: log).suffix(reportedLineCount))
    }

    /// Whether `line` is a DocC or compiler diagnostic.
    static func isDiagnostic(_ line: String) -> Bool {
        line.contains(" error: ") || line.contains(" warning: ")
    }

    /// `line` from its last `/<modulesDirectory>/` on, without the leading `/`.
    static func repoRelative(_ line: String, modulesDirectory: String = ModulesLocation.directory) -> String {
        guard let range = line.range(of: "/\(modulesDirectory)/", options: .backwards) else {
            return line
        }
        return String(line[line.index(after: range.lowerBound)...])
    }

    /// `sort -u`.
    static func sortedUnique(_ lines: [String]) -> [String] {
        Set(lines).sorted(by: DocsCatalogs.order)
    }

    /// The lines of `log`; a final newline ends the last line rather than starting an empty one.
    static func lines(of log: String) -> [String] {
        var lines = log.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if lines.last?.isEmpty == true {
            lines.removeLast()
        }
        return lines
    }
}
