//
//  RoadmapArchiveFolder.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `archive/<board>/` holds a board's rotated chunks and their README. While the live board exists the
//  folder only adds its archived done items to the board's count; once the board is gone the feature
//  is finished and the folder stands for it as a shipped board, named by the folder and described by
//  the frontmatter its last chunk kept — so a `depends_on` naming it resolves, exactly as one naming a
//  flat `archive/<board>.md` does.
//

import Foundation

/// A board's archive folder, read from its files' names and texts.
public enum RoadmapArchiveFolder {
    /// The folder's index file, never a chunk.
    public static let indexName = "README.md"

    /// The done items archived in the folder's chunks.
    public static func doneCount(files: [String: String]) -> Int {
        chunkNames(files).reduce(0) { $0 + doneCount(chunk: files[$1] ?? "") }
    }

    /// The done checkboxes under a chunk's ``RoadmapRotation/itemsHeading``, up to the next `## `.
    public static func doneCount(chunk: String) -> Int {
        let lines = RoadmapRotation.lines(of: chunk)
        guard let heading = lines.firstIndex(where: { $0 == RoadmapRotation.itemsHeading }) else {
            return 0
        }
        let fenced = RoadmapDoneItems.fencedLines(lines)
        var count = 0
        for index in (heading + 1) ..< lines.count {
            if !fenced[index], lines[index].hasPrefix("## ") {
                break
            }
            if !fenced[index], RoadmapBoard.checkbox(in: lines[index]) == .done {
                count += 1
            }
        }
        return count
    }

    /// The shipped board a finished feature's folder `slug` stands for: the feature, branch and
    /// `depends_on` of the chunk that kept the frontmatter (the last such in code-point order), every
    /// archived done item, no open one. `nil` when the folder holds no chunk.
    public static func board(slug: String, files: [String: String]) -> RoadmapBoard? {
        let chunks = chunkNames(files)
        guard !chunks.isEmpty else {
            return nil
        }
        let frontmatter = chunks.reversed()
            .lazy
            .map { RoadmapFrontmatter.parse(lines: RoadmapRotation.lines(of: files[$0] ?? "")) }
            .first { !$0.fields.isEmpty }
        return RoadmapBoard(slug: slug,
                            feature: frontmatter?.fields["feature"] ?? slug,
                            branch: frontmatter?.fields["branch"] ?? "",
                            dependsOn: frontmatter?.dependsOn ?? [],
                            shipped: true,
                            done: doneCount(files: files),
                            openItems: [])
    }

    /// The chunk file names in `files`, in code-point order: every `.md` but the index.
    static func chunkNames(_ files: [String: String]) -> [String] {
        files.keys
            .filter { $0.hasSuffix(".md") && $0 != indexName }
            .sorted(by: RoadmapDependencyOrder.precedes)
    }
}
