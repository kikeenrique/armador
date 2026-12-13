//
//  RoadmapLinkRebase.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Text a rotation moves out of `<board>.md` or `<board>.log.md` lands in `archive/<board>/<id>.md`,
//  two folders deeper, so every relative link and image target is recomputed to reach the same file
//  from there: resolved against the roadmap folder, `..` collapsed, then made relative to the chunk's
//  folder. Which targets a line offers is `MarkdownLinkTargets`'s reading; a URL with a scheme, a
//  root-absolute path, an anchor-only target, and anything in a fenced block are left as written.
//

import Foundation

/// Rewrites relative Markdown link targets so they resolve from another folder.
public enum RoadmapLinkRebase {
    /// `lines`, written in the roadmap folder, with every relative target rewritten to resolve from
    /// `directory` (relative to the roadmap folder, `archive/<board>`).
    public static func rebase(_ lines: [Substring], into directory: String) -> [Substring] {
        let fenced = RoadmapDoneItems.fencedLines(lines)
        return lines.indices.map { index in
            fenced[index] ? lines[index] : Substring(rebase(line: String(lines[index]), into: directory))
        }
    }

    /// One line with its inline targets and a reference definition's target rewritten; code spans kept.
    static func rebase(line: String, into directory: String) -> String {
        MarkdownLinkTargets.rewritingTargets(in: line) { rebasedTarget($0, into: directory) }
    }

    /// `target` made to resolve from `directory` when it is relative; the anchor or query is kept.
    public static func rebasedTarget(_ target: String, into directory: String) -> String {
        guard MarkdownLinkTargets.isRelative(target) else {
            return target
        }
        let split = target.firstIndex { $0 == "#" || $0 == "?" } ?? target.endIndex
        let path = String(target[..<split])
        let suffix = target[split...]
        let directorySlash = path.hasSuffix("/") ? "/" : ""
        let resolved = MarkdownLinkTargets.normalized(path.split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init))
        let base = MarkdownLinkTargets.normalized(directory.split(separator: "/").map(String.init))
        var common = 0
        while common < base.count, common < resolved.count, base[common] == resolved[common], base[common] != ".." {
            common += 1
        }
        let parts = Array(repeating: "..", count: base.count - common) + resolved[common...]
        let rebased = parts.isEmpty ? "." : parts.joined(separator: "/")
        return rebased + directorySlash + suffix
    }
}
