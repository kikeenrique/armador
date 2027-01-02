//
//  RoadmapItemLine.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One labelled line of an `owner` or a `blocked` item, such as `- *Cost:* an afternoon, from the owner`.
public struct RoadmapItemLine: Equatable, Sendable {
    /// The label the line opens with.
    public let label: RoadmapItemLabel
    /// The text after the label, its continuation lines joined and its markdown stripped.
    public let text: String

    public init(label: RoadmapItemLabel, text: String) {
        self.label = label
        self.text = text
    }

    /// The lines with one of `labels` of the item whose checkbox is at `start` in a board's `lines`, in
    /// file order; any other label is plain text.
    ///
    /// The item's lines are those indented past its checkbox. A nested checkbox item keeps its own lines,
    /// and a fenced block inside the item is an example. A label with no text after it is no line.
    static func read(_ lines: [Substring], itemAt start: Int, labels: [RoadmapItemLabel]) -> [RoadmapItemLine] {
        guard !labels.isEmpty else {
            return []
        }
        let block = Array(lines[start ..< RoadmapDoneItems.blockEnd(lines, at: start)])
        let fenced = RoadmapDoneItems.fencedLines(block)
        var found: [RoadmapItemLine] = []
        var index = 1
        while index < block.count {
            if !fenced[index], RoadmapBoard.checkbox(in: block[index]) != nil {
                index = RoadmapDoneItems.blockEnd(block, at: index)
                continue
            }
            guard !fenced[index], let opening = opening(block[index], labels: labels) else {
                index += 1
                continue
            }
            var pieces = [opening.text]
            index += 1
            while index < block.count, !fenced[index], let more = RoadmapHeadline.continuation(block[index]) {
                pieces.append(more)
                index += 1
            }
            let text = RoadmapHeadline.strip(pieces.joined(separator: " "))
            if !text.isEmpty {
                found.append(RoadmapItemLine(label: opening.label, text: text))
            }
        }
        return found
    }

    /// The one of `labels` a list item opens with, in italics, and the rest of its line; `nil` for any
    /// other line.
    private static func opening(_ line: Substring, labels: [RoadmapItemLabel]) -> (label: RoadmapItemLabel, text: String)? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        for label in labels {
            let prefix = "- *\(label.rawValue)*"
            if trimmed.hasPrefix(prefix) {
                return (label, String(trimmed.dropFirst(prefix.count)))
            }
        }
        return nil
    }
}
