//
//  MarkdownLinkCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The dead-link pass of `markdown-check`: every relative link target in a file, resolved against
/// the file's folder, must name a file or folder that exists.
///
/// Targets are read by `MarkdownLinkTargets` (inline links and images, angle-bracket targets,
/// titles, reference definitions; code spans skipped), lines in fenced blocks are skipped, and a
/// `#fragment` or `?query` is dropped before the path is resolved, so anchors are not checked. The
/// check never touches the file system itself: the caller says what exists.
///
/// Two kinds of target are not file paths and are left to what does resolve them: in a DocC
/// catalog page, a bare name with no `/` is a catalog resource DocC finds by name, rendered into a
/// gitignored `Resources/` folder, and `docs --check` reports one it cannot find; and a file in a
/// folder named after a converted document (`<name>.pdf/`, `<name>.png/`) is the converter's output,
/// whose combined page names images by the bare names they have in its per-page folders.
public enum MarkdownLinkCheck {
    /// The folder-name suffixes that mark a converter's output for one source document.
    static let convertedDocumentFolderSuffixes = [".pdf", ".png"]

    /// The dead links in the file at `path` (relative to the root `exists` answers for), by line.
    public static func findings(path: String, text: String, exists: (String) -> Bool) -> [MarkdownFinding] {
        guard !isConvertedDocument(path: path) else {
            return []
        }
        let isDocC = MarkdownSpanCheck.isDocC(path: path)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.hasSuffix("\r") ? $0.dropLast() : $0 }
        let fenced = RoadmapDoneItems.fencedLines(lines)
        var findings: [MarkdownFinding] = []
        for (index, line) in lines.enumerated() where !fenced[index] {
            for target in MarkdownLinkTargets.targets(in: String(line)) where !(isDocC && !target.contains("/")) {
                guard let resolved = resolvedPath(of: target, inFileAt: path), !exists(resolved) else {
                    continue
                }
                findings.append(MarkdownFinding(line: index + 1, message: "dead link → \(target)", text: String(line)))
            }
        }
        return findings
    }

    /// Whether the file at `path` sits in a folder named after a converted document.
    static func isConvertedDocument(path: String) -> Bool {
        path.split(separator: "/").dropLast().contains { folder in
            convertedDocumentFolderSuffixes.contains { folder.hasSuffix($0) }
        }
    }

    /// The repo-relative path `target` names from the file at `path`; `nil` when the target is not
    /// a relative path, or names only an anchor or a query. A path that climbs above the root is
    /// returned with its leading `..`, which names nothing inside the repo.
    static func resolvedPath(of target: String, inFileAt path: String) -> String? {
        guard MarkdownLinkTargets.isRelative(target) else {
            return nil
        }
        let split = target.firstIndex { $0 == "#" || $0 == "?" } ?? target.endIndex
        let written = String(target[..<split])
        let decoded = written.removingPercentEncoding ?? written
        guard !decoded.isEmpty else {
            return nil
        }
        let folder = path.split(separator: "/").dropLast().map(String.init)
        let components = folder + decoded.split(separator: "/").map(String.init)
        let resolved = MarkdownLinkTargets.normalized(components)
        return resolved.isEmpty ? "." : resolved.joined(separator: "/")
    }

    /// The closing summary: a pass over `files` files, or a failure with its counts.
    public static func summary(findings: Int, filesWithFindings: Int, files: Int) -> [String] {
        guard findings > 0 else {
            return ["Markdown link check passed: \(files) file(s)"]
        }
        return ["Markdown link check failed: \(findings) dead link(s) in \(filesWithFindings) of \(files) file(s)."]
    }

    /// The last line of a `markdown-check` run in which either pass found something, nil when both
    /// passed: the link summary comes last and may read "passed" when only the span pass failed.
    public static func closingFailure(spanFindings: Int, deadLinks: Int) -> String? {
        guard spanFindings + deadLinks > 0 else {
            return nil
        }
        return "✗ markdown-check failed: \(spanFindings) span finding(s), \(deadLinks) dead link(s)."
    }
}
