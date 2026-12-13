//
//  LineCounter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Counts lines the way `wc -l` does — one per `\n` byte.
///
/// So the code-measures numbers are reproducible with `wc -l`: a last line with no trailing newline
/// does not count, and `\r\n` counts once. Counting bytes also needs no text decoding.
public enum LineCounter {
    /// Lines in a buffer: the number of `0x0A` bytes it contains.
    public static func lines(in data: Data) -> Int {
        data.reduce(into: 0) { total, byte in
            if byte == 0x0A {
                total += 1
            }
        }
    }

    /// Lines in the file at `path`, or `nil` when it cannot be read — a tracked-but-missing file (a
    /// stale index, a partial checkout) is a fact to report, not a zero to fold silently into a total.
    public static func lines(atPath path: String) -> Int? {
        guard let data = FileManager.default.contents(atPath: path) else {
            return nil
        }
        return lines(in: data)
    }
}
