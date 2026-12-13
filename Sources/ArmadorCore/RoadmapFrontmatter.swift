//
//  RoadmapFrontmatter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The YAML-ish header of a roadmap board: a first line `---`, `key: value` lines, and a closing
//  `---` line. Not YAML — each line with a colon is split at its first one and both halves trimmed,
//  and `depends_on: [a, "b"]` is read as a comma list with its brackets and quotes stripped.
//

import Foundation

/// A board's frontmatter fields, and where its body starts.
public struct RoadmapFrontmatter: Equatable, Sendable {
    /// Every `key: value` line, a later key replacing an earlier one.
    public let fields: [String: String]
    /// The 0-based index of the first body line in the text's `\n`-separated lines: 0 when the board
    /// has no frontmatter.
    public let bodyStart: Int

    /// The `depends_on` list: brackets stripped, split on commas, each entry trimmed of whitespace
    /// and quotes; blank entries dropped.
    public var dependsOn: [String] {
        let whitespace = CharacterSet.whitespacesAndNewlines
        let raw = (fields["depends_on"] ?? "")
            .trimmingCharacters(in: whitespace)
            .trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            .trimmingCharacters(in: whitespace)
        guard !raw.isEmpty else {
            return []
        }
        return raw.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: whitespace) }
            .filter { !$0.isEmpty }
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")) }
    }

    public init(fields: [String: String], bodyStart: Int) {
        self.fields = fields
        self.bodyStart = bodyStart
    }

    /// Read the frontmatter of `lines` — a board's text split on `\n`, so the last element is what
    /// follows the final newline. A header needs its opening `---` on the first line, at least one
    /// line between, and a closing `---` line followed by a newline; anything else means no header.
    public static func parse(lines: [Substring]) -> RoadmapFrontmatter {
        guard lines.first == "---" else {
            return RoadmapFrontmatter(fields: [:], bodyStart: 0)
        }
        var closing: Int?
        var index = 2
        while index < lines.count - 1 {
            if lines[index] == "---" {
                closing = index
                break
            }
            index += 1
        }
        guard let closing else {
            return RoadmapFrontmatter(fields: [:], bodyStart: 0)
        }
        var fields: [String: String] = [:]
        for line in lines[1 ..< closing] {
            guard let colon = line.firstIndex(of: ":") else {
                continue
            }
            let key = line[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
            fields[key] = value
        }
        return RoadmapFrontmatter(fields: fields, bodyStart: closing + 1)
    }
}
