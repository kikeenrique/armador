//
//  RoadmapDoneItems.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A done item's block is its checkbox line plus every following line indented past the checkbox's
//  own indentation, blank lines included when an indented line follows them — Markdown's rule for what
//  belongs to a list item. A checkbox inside a fenced block is an example, not an item. A done item
//  whose block still holds an open checkbox stays on the board, because moving it would move open work.
//

import Foundation

/// The done items a rotation can move out of a board.
public enum RoadmapDoneItems {
    /// The line ranges of the movable done items in `lines`, scanning from `start`, in file order. A
    /// done item nested in a moved one rides inside its parent's range.
    public static func blocks(in lines: [Substring], from start: Int) -> [Range<Int>] {
        let fenced = fencedLines(lines)
        var blocks: [Range<Int>] = []
        var index = start
        while index < lines.count {
            guard !fenced[index], RoadmapBoard.checkbox(in: lines[index]) == .done else {
                index += 1
                continue
            }
            let end = blockEnd(lines, at: index)
            let holdsOpen = (index + 1 ..< end).contains { line in
                guard !fenced[line], case .open? = RoadmapBoard.checkbox(in: lines[line]) else {
                    return false
                }
                return true
            }
            if holdsOpen {
                index += 1
                continue
            }
            blocks.append(index ..< end)
            index = end
        }
        return blocks
    }

    /// The number of movable done items in a board's full `text`.
    public static func count(in text: String) -> Int {
        let lines = RoadmapRotation.lines(of: text)
        let frontmatter = RoadmapFrontmatter.parse(lines: lines)
        return blocks(in: lines, from: frontmatter.bodyStart).count
    }

    /// For each line, whether it is a fence line or sits inside a fenced block (``` or ~~~).
    static func fencedLines(_ lines: [Substring]) -> [Bool] {
        var inFence = false
        return lines.map { line in
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inFence.toggle()
                return true
            }
            return inFence
        }
    }

    /// The index after the last line of the item whose checkbox is at `start`.
    static func blockEnd(_ lines: [Substring], at start: Int) -> Int {
        let indent = indentation(of: lines[start])
        var end = start + 1
        var probe = start + 1
        while probe < lines.count {
            if isBlank(lines[probe]) {
                probe += 1
                continue
            }
            guard indentation(of: lines[probe]) > indent else {
                break
            }
            probe += 1
            end = probe
        }
        return end
    }

    /// The leading whitespace width of `line`, a tab counting four columns.
    static func indentation(of line: Substring) -> Int {
        var width = 0
        for character in line {
            if character == " " {
                width += 1
            } else if character == "\t" {
                width += 4
            } else {
                break
            }
        }
        return width
    }

    /// Whether `line` holds only whitespace.
    static func isBlank(_ line: Substring) -> Bool {
        line.allSatisfy(\.isWhitespace)
    }
}
