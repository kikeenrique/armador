//
//  RoadmapOpenItem.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One open item (`- [ ]`, at any indentation) of a board: where it is, the state tag it carries in
//  backticks right after its checkbox, and its headline for the `--open` view and the warnings.
//

import Foundation

/// An open roadmap item, read from its checkbox line and the lines that continue its bold headline.
public struct RoadmapOpenItem: Equatable, Sendable {
    /// The 1-based line number of the checkbox line in the board's file.
    public let line: Int
    /// The text of the leading code span after the checkbox, or `nil` when the item opens with none.
    public let tag: String?
    /// The item's headline, markdown stripped (``RoadmapHeadline``).
    public let headline: String

    /// The state the tag names, or `nil` for a missing tag or one outside the fixed set.
    public var state: RoadmapItemState? {
        tag.flatMap(RoadmapItemState.init(rawValue:))
    }

    public init(line: Int, tag: String?, headline: String) {
        self.line = line
        self.tag = tag
        self.headline = headline
    }

    /// Split the text after an open checkbox into its leading tag and the rest.
    ///
    /// The tag is the content of a code span that opens the text (leading whitespace skipped); text
    /// that does not open with a closed code span has no tag and is returned whole.
    public static func splitTag(_ text: Substring) -> (tag: String?, rest: Substring) {
        let trimmed = text.drop { $0 == " " || $0 == "\t" }
        guard trimmed.first == "`" else {
            return (nil, trimmed)
        }
        let afterOpen = trimmed.dropFirst()
        guard let close = afterOpen.firstIndex(of: "`") else {
            return (nil, trimmed)
        }
        let tag = String(afterOpen[..<close])
        let rest = afterOpen[afterOpen.index(after: close)...].drop { $0 == " " || $0 == "\t" }
        return (tag, rest)
    }
}
