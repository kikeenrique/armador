//
//  DocsCheckLog.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Reading one `--check` docbuild's combined output, as the shell task's grep/sed/sort pipelines read
//  it. A scheme build also doc-builds the module's dependencies, so only THIS module's own
//  diagnostics count — a dependency's warning would otherwise cascade under every dependent. DocC
//  prints each issue twice (a "(in target …)" line and a fix-it line): the target-annotated variant
//  is dropped and the rest deduplicated.
//

import Foundation

/// The lines of a `--check` docbuild log that the verdict and its report use.
public enum DocsCheckLog {
    /// How many `error:` lines and how many final log lines a failed build without module diagnostics
    /// reports.
    public static let reportedLineCount = 20

    /// `module`'s own diagnostics: the ` error: ` / ` warning: ` lines without `(in target `, that
    /// name a file under `Projects/<module>/`, with everything before the last `/Projects/` cut so
    /// the path is repo-relative — deduplicated and sorted.
    public static func moduleDiagnostics(in log: String, module: String) -> [String] {
        let own = lines(of: log).filter { line in
            isDiagnostic(line) && !line.contains("(in target ") && line.contains("Projects/\(module)/")
        }
        return sortedUnique(own.map(repoRelative))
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

    /// `line` from its last `/Projects/` on, without the leading `/` — `sed -E "s#^.*/(Projects/)#\1#"`.
    static func repoRelative(_ line: String) -> String {
        guard let range = line.range(of: "/Projects/", options: .backwards) else {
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
