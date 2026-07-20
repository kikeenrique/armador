//
//  Semver.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Lenient semantic-version parsing for the dependency-freshness report (ADR-0022, from the
//  deps-outdated script). Accepts a bare or `v`-prefixed version, optionally under a `refs/tags/`
//  path (`1.2.3`, `v7`, `refs/tags/1.5.0`); rejects prereleases (`1.0.0-rc.1`) and non-version tags
//  with a textual prefix (`docs-2`, `swiftlint-0.64.0`, date stamps). Pure and unit-testable.
//

import Foundation

public struct Semver: Comparable, Sendable {
    public let parts: [Int]
    public let raw: String

    public init?(tag: String) {
        let name = tag.split(separator: "/").last.map(String.init) ?? tag
        guard let match = name.range(of: #"\d+(\.\d+)*$"#, options: .regularExpression),
              // A digits-suffix match after a "-" is a prerelease (e.g. 1.0.0-rc.1 → "1").
              !name[..<match.lowerBound].contains("-") || name[..<match.lowerBound].hasSuffix("v")
        else {
            return nil
        }
        // Only take tags that are entirely a version (optionally "v"-prefixed): avoids picking up
        // unrelated tags like "docs-2" or date stamps living in the same repo.
        let prefix = name[..<match.lowerBound]
        guard prefix.isEmpty || prefix == "v" || prefix == "V" else {
            return nil
        }
        raw = name
        parts = name[match].split(separator: ".").compactMap { Int($0) }
        guard !parts.isEmpty else {
            return nil
        }
    }

    public static func < (lhs: Semver, rhs: Semver) -> Bool {
        for index in 0 ..< max(lhs.parts.count, rhs.parts.count) {
            let left = index < lhs.parts.count ? lhs.parts[index] : 0
            let right = index < rhs.parts.count ? rhs.parts[index] : 0
            if left != right {
                return left < right
            }
        }
        return false
    }

    public static func == (lhs: Semver, rhs: Semver) -> Bool {
        lhs.parts == rhs.parts
    }

    /// The greatest semver among `tags` (ignoring unparseable ones), or nil if none parse.
    public static func latest(fromTags tags: [String]) -> Semver? {
        tags.compactMap(Semver.init(tag:)).max()
    }

    /// The tag names in `git ls-remote --tags` output (strips `refs/tags/` and `^{}` deref markers).
    public static func tagNames(fromLsRemote output: String) -> [String] {
        output.split(separator: "\n").compactMap { line in
            guard let ref = line.split(separator: "\t").last else {
                return nil
            }
            return ref.replacingOccurrences(of: "refs/tags/", with: "")
                .replacingOccurrences(of: "^{}", with: "")
        }
    }
}
