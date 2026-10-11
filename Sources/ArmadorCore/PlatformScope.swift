//
//  PlatformScope.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The comment that states why a platform guard keeps a test off a platform. The convention
//  (`specs/testing-strategy.md` § *Platform scope comments*) is the LAST paragraph of the comment block
//  directly above the guard — no blank line between — starting
//
//      // Platform scope (<class>): <why>
//
//  and running on through any further `//` lines down to the guard. `<class>` is one of R1, R2, R3 or
//  Variant (`reference/test-matrix.md` § 4); `<why>` is the reason, which the matrix prints as is.
//  Explanatory comment lines may sit above that paragraph and are not read.
//

/// A guard's stated platform scope: its class and the reason, read from the comment above it.
public struct PlatformScope: Equatable, Sendable {
    /// Why a test is scoped to fewer platforms (`reference/test-matrix.md` § 4).
    public enum Kind: String, CaseIterable, Sendable {
        /// The platform genuinely lacks the feature under test.
        case r1 = "R1"
        /// A framework limitation keeps the test off the platform.
        case r2 = "R2"
        /// The idiom is not yet adapted to the platform — an open gap.
        case r3 = "R3"
        /// One platform's own version of a subject whose counterpart runs elsewhere — not a gap.
        case variant = "Variant"
    }

    /// What the comment block ending on the line above a guard says.
    public enum Reading: Equatable, Sendable {
        /// The block's last paragraph is a well-formed scope.
        case scope(PlatformScope)
        /// The block mentions the marker but not in the convention's shape.
        case malformed(String)
        /// No scope paragraph.
        case absent
    }

    /// The marker every scope paragraph starts with, after the `//`.
    public static let marker = "Platform scope"

    /// The class.
    public let kind: Kind
    /// The reason, with the comment markers removed and the lines joined by single spaces.
    public let why: String

    /// A scope of `kind` for `why`.
    public init(kind: Kind, why: String) {
        self.kind = kind
        self.why = why
    }

    /// Read the scope from `lines`, the lines of a file, for a guard on the zero-based line
    /// `guardIndex`: the comment block that ends on the line just above it.
    public static func read(lines: [Substring], guardIndex: Int) -> Reading {
        var block: [String] = []
        var index = guardIndex - 1
        while index >= 0 {
            let line = lines[index].drop(while: \.isWhitespace)
            guard line.hasPrefix("//") else {
                break
            }
            block.insert(String(line.drop { $0 == "/" }.drop(while: \.isWhitespace)), at: 0)
            index -= 1
        }
        guard let start = block.lastIndex(where: { $0.hasPrefix(marker) }) else {
            let mentions = block.contains { $0.contains(marker) }
            return mentions ? .malformed(block.joined(separator: " ")) : .absent
        }
        return parse(block[start...].joined(separator: " "))
    }

    /// Parse one scope paragraph, `Platform scope (<class>): <why>`, already joined into one line.
    static func parse(_ paragraph: String) -> Reading {
        let rest = paragraph.dropFirst(marker.count).drop(while: \.isWhitespace)
        guard rest.hasPrefix("("), let close = rest.firstIndex(of: ")") else {
            return .malformed(paragraph)
        }
        let name = rest[rest.index(after: rest.startIndex) ..< close]
        let afterClass = rest[rest.index(after: close)...]
        guard let kind = Kind(rawValue: String(name)), afterClass.hasPrefix(":") else {
            return .malformed(paragraph)
        }
        let why = afterClass.dropFirst()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard !why.isEmpty else {
            return .malformed(paragraph)
        }
        return .scope(PlatformScope(kind: kind, why: why))
    }
}
