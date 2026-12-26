//
//  TestPlanFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One checked-in Xcode test plan: its targets, their tag filters and the options armador's checks read,
/// for `armador test-matrix` and `armador check-test-plans` (`specs/testing-strategy.md` § *The lanes
/// are five test plans on ONE scheme*).
///
/// Only the fields those commands assert on are read; anything else Xcode writes is ignored, so a plan
/// gaining an unrelated option changes nothing here.
public struct TestPlanFile: Equatable, Sendable {
    /// One target entry of the plan.
    public struct Entry: Equatable, Sendable {
        /// The target's name.
        public let target: String
        /// Tags of which a test must carry one to run; empty when the plan selects by target only.
        public let selectedTags: [String]
        /// Tags whose tests the plan skips.
        public let skippedTags: [String]
        /// The target's `containerPath`, `container:<project>`; empty when absent.
        public let containerPath: String
        /// The target's `identifier`; empty when absent.
        public let identifier: String
        /// The entry's "Execute in parallel" setting; nil when the plan leaves it to the editor default.
        public let parallelizable: Bool?
        /// Tests the entry selects by name; empty when absent, which means the same to every check.
        public let selectedTests: [String]
        /// Tests the entry skips by name; empty when absent.
        public let skippedTests: [String]
        /// Whether the plan runs the target; false only when the entry says `"enabled" : false`.
        public let isEnabled: Bool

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
    /// The file format's `version`; nil when absent.
    public let version: Int?
    /// The plan's `defaultOptions`.
    public let defaultOptions: Options
    /// Its configurations, in file order.
    public let configurations: [Configuration]

    /// Whether the plan selects tests by tag on any of its targets.
    public var selectsByTag: Bool {
        entries.contains { !$0.selectedTags.isEmpty }
    }

    /// The names of the targets the plan lists, in file order.
    public var targetNames: [String] {
        entries.map(\.target)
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
            let reference = target["target"] as? [String: Any]
            guard let name = reference?["name"] as? String else {
                throw .unreadable(path: path, reason: "a `testTargets` entry names no target")
            }
            entries.append(Entry(target: name,
                                 selectedTags: Self.tags(target["selectedTags"]),
                                 skippedTags: Self.tags(target["skippedTags"]),
                                 containerPath: reference?["containerPath"] as? String ?? "",
                                 identifier: reference?["identifier"] as? String ?? "",
                                 parallelizable: target["parallelizable"] as? Bool,
                                 selectedTests: target["selectedTests"] as? [String] ?? [],
                                 skippedTests: target["skippedTests"] as? [String] ?? [],
                                 isEnabled: target["enabled"] as? Bool ?? true))
        }
        self.name = name
        self.entries = entries
        version = object["version"] as? Int
        defaultOptions = Options(object["defaultOptions"])
        configurations = (object["configurations"] as? [[String: Any]] ?? []).map(Configuration.init)
    }

    /// The `tags` list of a `selectedTags` / `skippedTags` object.
    static func tags(_ value: Any?) -> [String] {
        ((value as? [String: Any])?["tags"] as? [String]) ?? []
    }
}
