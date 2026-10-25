//
//  RoadmapLinkRebase.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Text a rotation moves out of `<board>.md` or `<board>.log.md` lands in `archive/<board>/<id>.md`,
//  two folders deeper, so every relative link and image target is recomputed to reach the same file
//  from there: resolved against the roadmap folder, `..` collapsed, then made relative to the chunk's
//  folder. Inline targets (`](target)`, `](<target>)`, with an optional title) and reference
//  definitions (`[id]: target`) are rewritten; a URL with a scheme, a root-absolute path, an
//  anchor-only target, and anything in a code span or a fenced block are left as written.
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
        rewritingTargets(in: line) { rebasedTarget($0, into: directory) }
    }

    /// `line` with each inline link target and a reference definition's target replaced by
    /// `transform`'s result, in reading order; targets inside code spans are not offered.
    static func rewritingTargets(in line: String, _ transform: (String) -> String) -> String {
        let characters = Array(line)
        var output = ""
        var index = 0
        if let definition = referenceDefinition(characters) {
            output = String(characters[..<definition.lowerBound]) + transform(String(characters[definition]))
            index = definition.upperBound
        }
        while index < characters.count {
            if characters[index] == "`", let end = codeSpanEnd(characters, from: index) {
                output += String(characters[index ..< end])
                index = end
                continue
            }
            if characters[index] == "]", index + 1 < characters.count, characters[index + 1] == "(",
               let target = inlineTarget(characters, from: index + 2) {
                output += String(characters[index ..< target.lowerBound])
                output += transform(String(characters[target]))
                index = target.upperBound
                continue
            }
            output.append(characters[index])
            index += 1
        }
        return output
    }

    /// `target` made to resolve from `directory` when it is relative; the anchor or query is kept.
    public static func rebasedTarget(_ target: String, into directory: String) -> String {
        guard isRelative(target) else {
            return target
        }
        let split = target.firstIndex { $0 == "#" || $0 == "?" } ?? target.endIndex
        let path = String(target[..<split])
        let suffix = target[split...]
        let directorySlash = path.hasSuffix("/") ? "/" : ""
        let resolved = normalized(path.split(separator: "/", omittingEmptySubsequences: true).map(String.init))
        let base = normalized(directory.split(separator: "/").map(String.init))
        var common = 0
        while common < base.count, common < resolved.count, base[common] == resolved[common], base[common] != ".." {
            common += 1
        }
        let parts = Array(repeating: "..", count: base.count - common) + resolved[common...]
        let rebased = parts.isEmpty ? "." : parts.joined(separator: "/")
        return rebased + directorySlash + suffix
    }

    /// Whether `target` is a relative path: not empty, not an anchor, no scheme, not root-absolute.
    static func isRelative(_ target: String) -> Bool {
        guard let first = target.first, first != "#", first != "/" else {
            return false
        }
        let beforeSlash = target.prefix { $0 != "/" && $0 != "#" && $0 != "?" }
        if let colon = beforeSlash.firstIndex(of: ":") {
            let scheme = beforeSlash[..<colon]
            return !(scheme.first?.isLetter == true && scheme.allSatisfy { $0.isLetter || $0.isNumber || "+-.".contains($0) })
        }
        return true
    }

    /// Path components with `.` dropped and `..` collapsed; a `..` past the start is kept.
    static func normalized(_ components: [String]) -> [String] {
        var result: [String] = []
        for component in components where component != "." && !component.isEmpty {
            if component == "..", let last = result.last, last != ".." {
                result.removeLast()
            } else {
                result.append(component)
            }
        }
        return result
    }

    /// The index after a code span opening at `start`, or `nil` when its backtick run never closes.
    static func codeSpanEnd(_ characters: [Character], from start: Int) -> Int? {
        var run = start
        while run < characters.count, characters[run] == "`" {
            run += 1
        }
        let length = run - start
        var index = run
        while index < characters.count {
            guard characters[index] == "`" else {
                index += 1
                continue
            }
            var close = index
            while close < characters.count, characters[close] == "`" {
                close += 1
            }
            if close - index == length {
                return close
            }
            index = close
        }
        return nil
    }

    /// The target of an inline link whose `(` precedes `start`: inside `<…>`, or up to whitespace or
    /// the closing `)` with balanced parentheses. `nil` when the link never closes.
    static func inlineTarget(_ characters: [Character], from start: Int) -> Range<Int>? {
        guard start < characters.count else {
            return nil
        }
        if characters[start] == "<" {
            guard let close = characters[(start + 1)...].firstIndex(of: ">") else {
                return nil
            }
            return (start + 1) ..< close
        }
        var depth = 0
        var index = start
        while index < characters.count {
            let character = characters[index]
            if character.isWhitespace || (character == ")" && depth == 0) {
                return start ..< index
            }
            if character == "(" {
                depth += 1
            } else if character == ")" {
                depth -= 1
            }
            index += 1
        }
        return nil
    }

    /// The target of a reference definition line (`[id]: target`, up to three spaces of indent).
    static func referenceDefinition(_ characters: [Character]) -> Range<Int>? {
        var index = 0
        while index < characters.count, index < 3, characters[index] == " " {
            index += 1
        }
        guard index < characters.count, characters[index] == "[",
              let close = characters[index...].firstIndex(of: "]"),
              close + 1 < characters.count, characters[close + 1] == ":" else {
            return nil
        }
        var start = close + 2
        while start < characters.count, characters[start] == " " {
            start += 1
        }
        if start < characters.count, characters[start] == "<",
           let end = characters[(start + 1)...].firstIndex(of: ">") {
            return (start + 1) ..< end
        }
        var end = start
        while end < characters.count, !characters[end].isWhitespace {
            end += 1
        }
        return end > start ? start ..< end : nil
    }
}
