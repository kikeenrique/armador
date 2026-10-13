//
//  TestPlanFile.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A checked-in `*.xctestplan`, read for `armador test-matrix`: which targets the plan runs, and the
//  tags that select or skip tests inside each (`specs/testing-strategy.md` § *The lanes are five
//  test plans on ONE scheme*). The plan's name is its file name.
//

import Foundation

/// The targets and tag filters of one Xcode test plan.
public struct TestPlanFile: Equatable, Sendable {
    /// One target entry of the plan.
    public struct Entry: Equatable, Sendable {
        /// The target's name.
        public let target: String
        /// Tags of which a test must carry one to run; empty when the plan selects by target only.
        public let selectedTags: [String]
        /// Tags whose tests the plan skips.
        public let skippedTags: [String]

        /// Whether a test of this target that carries `tags` runs under this entry.
        public func runs(tags: Set<String>) -> Bool {
            if !selectedTags.isEmpty, tags.isDisjoint(with: selectedTags) {
                return false
            }
            return tags.isDisjoint(with: skippedTags)
        }
    }

    /// The plan's name (`Logic`, `Snapshot`, …).
    public let name: String
    /// Its target entries, in file order.
    public let entries: [Entry]

    /// Whether the plan selects tests by tag on any of its targets.
    public var selectsByTag: Bool {
        entries.contains { !$0.selectedTags.isEmpty }
    }

    /// The plan read from `json`, the file's contents; `name` is its file name without the extension.
    public init(name: String, json: String) throws(TestMatrixProblem) {
        let path = "\(name).xctestplan"
        guard let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
              let targets = object["testTargets"] as? [[String: Any]] else {
            throw .unreadable(path: path, reason: "not a test plan with a `testTargets` list")
        }
        var entries: [Entry] = []
        for target in targets {
            guard let name = (target["target"] as? [String: Any])?["name"] as? String else {
                throw .unreadable(path: path, reason: "a `testTargets` entry names no target")
            }
            entries.append(Entry(target: name,
                                 selectedTags: Self.tags(target["selectedTags"]),
                                 skippedTags: Self.tags(target["skippedTags"])))
        }
        self.name = name
        self.entries = entries
    }

    /// The `tags` list of a `selectedTags` / `skippedTags` object.
    static func tags(_ value: Any?) -> [String] {
        ((value as? [String: Any])?["tags"] as? [String]) ?? []
    }
}
