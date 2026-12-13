//
//  RoadmapInboundLinks.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  When a rotation removes a finished board's live files, links to them from other files would go
//  dead, so each one is re-pointed: a relative target is resolved against its file's folder, and when
//  it names a removed file it is rewritten to that file's replacement, made relative to the same
//  folder. Paths are all relative to one root (the repo, or the roadmap folder), never absolute. Only
//  the target changes — link text, title and prose stay byte for byte — and URLs, root-absolute and
//  anchor-only targets, code spans and fenced blocks are left as written, exactly as
//  ``RoadmapLinkRebase`` leaves them. A `#fragment` or `?query` on the link wins over the
//  replacement's own anchor: a board's headings and its log's dated sections move verbatim into the
//  chunk, so their anchors still resolve there. A link from the replacement file to itself keeps only
//  its anchor.
//

import Foundation

/// Re-points relative Markdown links that name files a rotation removes.
public enum RoadmapInboundLinks {
    /// The `files` whose links name a key of `targets`, with those targets re-pointed to its value —
    /// a path, optionally with a `#anchor` used when the link carries none. Files with nothing to
    /// re-point are left out.
    public static func rewrite(_ files: [(path: String, text: String)], targets: [String: String]) -> [RoadmapInboundFile] {
        guard !targets.isEmpty else {
            return []
        }
        let normalizedTargets = Dictionary(targets.map { (normalized($0.key), $0.value) }) { first, _ in first }
        return files.compactMap { rewrite(path: $0.path, text: $0.text, targets: normalizedTargets) }
    }

    /// The files a finished rotation reads for links to what it removes: of the `tracked` Markdown
    /// paths, those under `documentation/` and `AGENTS.md`; every `roadmapFiles` path, so a roadmap
    /// folder outside `documentation/` is read too; never an `excluded` path. Unique and sorted.
    public static func scannedPaths(tracked: [String], roadmapFiles: [String], excluding excluded: Set<String>) -> [String] {
        let documentation = tracked.filter { $0.hasPrefix("documentation/") || $0 == "AGENTS.md" }
        let paths = Set((documentation + roadmapFiles).map(normalized)).subtracting(excluded.map(normalized))
        return paths.sorted()
    }

    /// One file's result, or `nil` when no link in it names a target.
    static func rewrite(path: String, text: String, targets: [String: String]) -> RoadmapInboundFile? {
        let directory = folder(of: path)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let fenced = RoadmapDoneItems.fencedLines(lines)
        var rewrites: [RoadmapInboundRewrite] = []
        var output: [String] = []
        for (index, line) in lines.enumerated() {
            guard !fenced[index] else {
                output.append(String(line))
                continue
            }
            output.append(MarkdownLinkTargets.rewritingTargets(in: String(line)) { target in
                guard let replacement = repointed(target, in: directory, of: path, targets: targets) else {
                    return target
                }
                rewrites.append(RoadmapInboundRewrite(path: path,
                                                      line: index + 1,
                                                      oldTarget: target,
                                                      newTarget: replacement))
                return replacement
            })
        }
        guard !rewrites.isEmpty else {
            return nil
        }
        return RoadmapInboundFile(path: path, text: output.joined(separator: "\n"), rewrites: rewrites)
    }

    /// `target`, written in `directory` of the file at `path`, re-pointed when it names a key of
    /// `targets`; `nil` when it names none.
    static func repointed(_ target: String, in directory: String, of path: String, targets: [String: String]) -> String? {
        guard MarkdownLinkTargets.isRelative(target) else {
            return nil
        }
        let split = target.firstIndex { $0 == "#" || $0 == "?" } ?? target.endIndex
        let resolved = normalized(directory + "/" + target[..<split])
        guard let destination = targets[resolved] else {
            return nil
        }
        let anchorStart = destination.firstIndex(of: "#") ?? destination.endIndex
        let destinationPath = normalized(String(destination[..<anchorStart]))
        let suffix = target[split...]
        let fragment = suffix.isEmpty ? String(destination[anchorStart...]) : String(suffix)
        if destinationPath == normalized(path) {
            return fragment.isEmpty ? String(destinationPath.split(separator: "/").last ?? "") : fragment
        }
        return RoadmapLinkRebase.rebasedTarget(destinationPath, into: directory) + fragment
    }

    /// `path` with `.` and empty components dropped and `..` collapsed.
    public static func normalized(_ path: String) -> String {
        MarkdownLinkTargets.normalized(path.split(separator: "/").map(String.init)).joined(separator: "/")
    }

    /// The folder holding the file at `path`; empty at the root.
    static func folder(of path: String) -> String {
        path.split(separator: "/").dropLast().joined(separator: "/")
    }
}
