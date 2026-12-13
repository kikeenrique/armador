//
//  MarkdownInlineParser+Scanning.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension MarkdownInlineParser {
    /// The length of the run of the scalar at `index`.
    func runLength(at index: Int) -> Int {
        var end = index
        while end < scalars.count, scalars[end] == scalars[index] {
            end += 1
        }
        return end - index
    }

    /// The start of the next backtick run of exactly `length`, or `nil`: the run is then literal.
    func closingBacktickRun(length: Int, from start: Int) -> Int? {
        var index = start
        while index < scalars.count {
            if scalars[index] == "`" {
                let run = runLength(at: index)
                if run == length {
                    return index
                }
                index += run
            } else {
                index += 1
            }
        }
        return nil
    }

    /// The `>` closing an autolink (`<scheme:…>`) or an inline HTML tag that opens at `start`.
    func tagEnd(from start: Int) -> Int? {
        guard start + 1 < scalars.count else {
            return nil
        }
        let first = scalars[start + 1]
        guard first.properties.isAlphabetic || first == "/" || first == "!" || first == "?" else {
            return nil
        }
        var index = start + 1
        while index < scalars.count {
            switch scalars[index] {
            case ">":
                return index
            case "<":
                return nil
            default:
                index += 1
            }
        }
        return nil
    }

    /// The `)` that balances the `(` at `start` — a link destination is never emphasis.
    func linkDestinationEnd(from start: Int) -> Int? {
        var depth = 0
        var index = start
        while index < scalars.count {
            switch scalars[index] {
            case "\\":
                index += 1
            case "(":
                depth += 1
            case ")":
                depth -= 1
                if depth == 0 {
                    return index
                }
            default:
                break
            }
            index += 1
        }
        return nil
    }
}
