//
//  LineCounter.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `wc -l` semantics, deliberately: a line is a `\n` byte, so a file whose last line has no trailing
//  newline contributes one fewer than the number of text lines you would see in an editor. The doc's
//  numbers are meant to be reproducible with `git ls-files '*.swift' | xargs wc -l`, and a "smarter"
//  count that rounded the final partial line up would silently disagree with that.
//
//  Counting bytes rather than splitting a decoded `String` also keeps the pass cheap over ~1200 files
//  and immune to encoding surprises: `\r\n` contributes exactly one line, as `wc -l` reports it.
//

import Foundation

/// Counts lines the way `wc -l` does — one per `\n` byte.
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
