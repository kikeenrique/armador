//
//  TestPlanCheck+ContractCoverage.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

public extension TestPlanCheck {
    /// Every test target whose sources use the Contract plan's tag is listed in the Contract plan: the
    /// Logic plan skips that tag on every target, so a tagged suite in a target the Contract plan does
    /// not list runs in neither plan, and stays green while nothing runs it.
    ///
    /// The tag is the one every Contract entry selects; with none, or with several, ``contractProblems``
    /// already reports the plan and this rule has nothing to read. A problem names the target and the
    /// first of its files, in path order, that uses the tag (``usesTag(_:in:)``).
    static func contractCoverageProblems(contract: TestPlanFile, testSources: [String: [String: String]]) -> [String] {
        let tags = Set(contract.entries.flatMap(\.selectedTags))
        guard tags.count == 1, let tag = tags.first else {
            return []
        }
        let listed = Set(contract.targetNames)
        return testSources.keys.sorted().compactMap { target in
            guard !listed.contains(target), let files = testSources[target] else {
                return nil
            }
            guard let path = files.keys.sorted().first(where: { usesTag(tag, in: files[$0] ?? "") }) else {
                return nil
            }
            return "\(target) uses \(tag) in \(path), but the Contract plan does not list it, "
                + "so no plan runs those tests"
        }
    }

    /// Whether `text` uses `tag`, spelled as the plan's filter names it (with its leading dot): the tag
    /// followed by a character that cannot continue an identifier, or by the line's end, on a line that
    /// is not only a comment.
    ///
    /// A tag after code on a line that ends in a comment counts, and so does one inside a string: the
    /// rule reads lines, not Swift, so it can only err towards asking for a plan entry.
    static func usesTag(_ tag: String, in text: String) -> Bool {
        text.split(separator: "\n", omittingEmptySubsequences: true).contains { line in
            let code = line.drop { $0 == " " || $0 == "\t" }
            guard !code.hasPrefix("//"), !code.hasPrefix("/*") else {
                return false
            }
            var rest = code[...]
            while let range = rest.range(of: tag) {
                guard let next = rest[range.upperBound...].first, next.isLetter || next.isNumber || next == "_" else {
                    return true
                }
                rest = rest[range.upperBound...]
            }
            return false
        }
    }
}
