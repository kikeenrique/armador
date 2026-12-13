//
//  TestPartsFile+Rules.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The rules ``TestPartsFile/problems`` checks, one group, part and run at a time. Internal rather than
//  private only because they live in their own file.
//

extension TestPartsFile {
    /// A non-empty word without whitespace or `/`, since it names `build/` files.
    static func isPlainWord(_ text: String) -> Bool {
        !text.isEmpty && !text.contains { $0.isWhitespace || $0 == "/" }
    }

    /// An `-only-testing:` selector: one to three non-empty `/`-separated components without whitespace.
    static func isTestSelector(_ text: String) -> Bool {
        let components = text.split(separator: "/", omittingEmptySubsequences: false)
        return (1 ... 3).contains(components.count)
            && components.allSatisfy { !$0.isEmpty && !$0.contains { $0.isWhitespace } }
    }

    /// The rules about one group and its parts.
    func groupProblems(_ group: TestPartsGroup) -> [String] {
        var problems: [String] = []
        if group.name.isEmpty {
            problems.append("a group has no name")
        }
        if group.parts.isEmpty {
            problems.append("group '\(group.name)' has no part")
        }
        problems += duplicates(group.parts.map(\.name)).map { "group '\(group.name)': the part name '\($0)' is used twice" }
        problems += duplicates(group.runs.map(\.runLabel)).map { "group '\(group.name)': the label '\($0)' is used twice" }
        let simulators = group.parts.compactMap(\.simulatorVariable)
        problems += duplicates(simulators).map { variable in
            let names = group.parts.filter { $0.simulatorVariable == variable }.map { "'\($0.name)'" }
            return "group '\(group.name)': parts \(names.joined(separator: ", ")) share the \(variable) simulator — "
                + "one simulator's runs go in one part, one after the other"
        }
        for part in group.parts {
            problems += partProblems(part, in: group)
        }
        return problems
    }

    /// The rules about one part and its runs.
    func partProblems(_ part: TestPart, in group: TestPartsGroup) -> [String] {
        var problems: [String] = []
        let place = "group '\(group.name)', part '\(part.name)'"
        if !Self.isPlainWord(part.name) {
            problems.append("\(place): a part name must be a non-empty word without spaces or '/'")
        }
        if part.runs.isEmpty {
            problems.append("\(place): has no run")
        }
        let variables = part.runs.compactMap(\.simulatorVariable)
        if Set(variables).count > 1 {
            problems.append("\(place): its runs land on more than one simulator (\(variables.joined(separator: ", "))) "
                + "— a part is one device")
        }
        for run in part.runs {
            problems += runProblems(run, place: "\(place), run '\(run.runLabel)'")
        }
        return problems
    }

    /// The rules about one run.
    func runProblems(_ run: TestPartRun, place: String) -> [String] {
        var problems: [String] = []
        if !Self.isPlainWord(run.label) {
            problems.append("\(place): a label must be a non-empty word without spaces or '/'")
        }
        if run.plan.isEmpty {
            problems.append("\(place): names no plan")
        }
        if run.testDevice == nil {
            let known = TestDevice.allCases.map(\.rawValue).joined(separator: ", ")
            problems.append("\(place): '\(run.device)' is not a device (\(known))")
        }
        for selector in run.onlyTesting where !Self.isTestSelector(selector) {
            problems.append("\(place): '\(selector)' is not a test selector (<Target>[/<Class>[/<method>]])")
        }
        if let mode = run.recordSnapshots {
            if SnapshotRecordMode(rawValue: mode) == nil {
                problems.append("\(place): '\(mode)' is not a snapshot recording mode")
            }
            if run.testDevice != .iPhone {
                problems.append("\(place): a run that compares snapshot references stays on the canonical iPhone")
            }
        }
        return problems
    }

    /// The values that occur more than once, each once, in first-occurrence order.
    func duplicates<Value: Hashable>(_ values: [Value]) -> [Value] {
        var seen: Set<Value> = []
        var reported: Set<Value> = []
        var result: [Value] = []
        for value in values where !seen.insert(value).inserted && reported.insert(value).inserted {
            result.append(value)
        }
        return result
    }
}
