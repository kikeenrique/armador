//
//  RoadmapBoard.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One `documentation/roadmap/<feature>.md` (or `archive/<feature>.md`) board, read from its text:
//  the frontmatter's `feature`, `branch` and `depends_on`, every checkbox line at any indentation —
//  `- [ ]` open, `- [x]` / `- [X]` done — and, for each open one, its state tag and headline. A tag
//  on a done item is not read. Checkboxes are counted wherever they sit in the body, fenced examples
//  included, exactly as the board view always counted them.
//

import Foundation

/// A parsed roadmap board.
public struct RoadmapBoard: Equatable, Sendable {
    /// The file name without `.md` — the id `depends_on` refers to.
    public let slug: String
    /// The frontmatter's `feature`, or the slug when it has none.
    public let feature: String
    /// The frontmatter's `branch`, or empty.
    public let branch: String
    /// The slugs this board's feature depends on.
    public let dependsOn: [String]
    /// Whether the board lives in `archive/`.
    public let shipped: Bool
    /// The number of done checkboxes.
    public let done: Int
    /// Every open checkbox, in file order.
    public let openItems: [RoadmapOpenItem]

    /// The number of open checkboxes.
    public var pending: Int {
        openItems.count
    }

    /// The board's derived status.
    public var status: RoadmapBoardStatus {
        RoadmapBoardStatus.derive(shipped: shipped, pending: pending, done: done)
    }

    /// How many open items carry each valid state tag; states with none are absent.
    public var stateCounts: [RoadmapItemState: Int] {
        var counts: [RoadmapItemState: Int] = [:]
        for item in openItems {
            if let state = item.state {
                counts[state, default: 0] += 1
            }
        }
        return counts
    }

    public init(slug: String,
                feature: String,
                branch: String,
                dependsOn: [String],
                shipped: Bool,
                done: Int,
                openItems: [RoadmapOpenItem]) {
        self.slug = slug
        self.feature = feature
        self.branch = branch
        self.dependsOn = dependsOn
        self.shipped = shipped
        self.done = done
        self.openItems = openItems
    }

    /// Parse the board at `slug` from its full `text`.
    public static func parse(slug: String, text: String, shipped: Bool) -> RoadmapBoard {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
        let frontmatter = RoadmapFrontmatter.parse(lines: lines)
        var done = 0
        var openItems: [RoadmapOpenItem] = []
        var index = frontmatter.bodyStart
        while index < lines.count {
            switch checkbox(in: lines[index]) {
            case .done:
                done += 1
            case let .open(rest):
                let split = RoadmapOpenItem.splitTag(rest)
                let headline = RoadmapHeadline.extract(first: split.rest, following: lines[(index + 1)...])
                openItems.append(RoadmapOpenItem(line: index + 1, tag: split.tag, headline: headline))
            case nil:
                break
            }
            index += 1
        }
        return RoadmapBoard(slug: slug,
                            feature: frontmatter.fields["feature"] ?? slug,
                            branch: frontmatter.fields["branch"] ?? "",
                            dependsOn: frontmatter.dependsOn,
                            shipped: shipped,
                            done: done,
                            openItems: openItems)
    }

    /// What a checkbox line is: whitespace, `-`, optional whitespace, then `[ ]` (open, with the text
    /// after it) or `[x]` / `[X]` (done); `nil` for any other line.
    static func checkbox(in line: Substring) -> RoadmapCheckbox? {
        var rest = line.drop { $0.isWhitespace }
        guard rest.first == "-" else {
            return nil
        }
        rest = rest.dropFirst().drop { $0.isWhitespace }
        if rest.hasPrefix("[ ]") {
            return .open(rest.dropFirst(3))
        }
        if rest.hasPrefix("[x]") || rest.hasPrefix("[X]") {
            return .done
        }
        return nil
    }
}
