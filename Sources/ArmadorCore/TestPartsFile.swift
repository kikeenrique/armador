//
//  TestPartsFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The repository's parts file, read by `armador test-parts`: the scheme, and named groups of parts
/// that run at the same time, each part on one of this worktree's simulators
/// (`specs/build-and-commands.md` § Tests, *`test-parts`*).
///
/// Which plans run on which devices is the repository's, never armador's (ADR-0009): the task names the
/// file, and armador only runs what it says, after checking the rules in ``problems``.
public struct TestPartsFile: Decodable, Equatable, Sendable {
    /// The scheme every run takes.
    public let scheme: String
    /// The groups, in file order.
    public let groups: [TestPartsGroup]

    /// Every broken rule, one line each; empty when the file can run (`TestPartsFile+Rules.swift`).
    ///
    /// - The scheme is named, and there is at least one group; group names are unique and non-empty.
    /// - A group has a part; its part names are unique, and so are its runs' file labels
    ///   (``TestPartRun/runLabel``), since they name `build/` files.
    /// - No two parts of a group land on one simulator: a worktree has one per model, so the Duo's cover
    ///   and inner runs go in one part, one after the other.
    /// - A part has a run, and all its runs land on one simulator.
    /// - A run names a plan and a known device, its label is a plain file-name word, its recording mode is
    ///   one of `SnapshotRecordMode`'s, each `onlyTesting` selector is `<Target>[/<Class>[/<method>]]`, and
    ///   a run that compares references stays on the canonical iPhone, as the reference lanes refuse
    ///   `--device`.
    public var problems: [String] {
        var problems: [String] = []
        if scheme.isEmpty {
            problems.append("the file names no scheme")
        }
        if groups.isEmpty {
            problems.append("the file has no group")
        }
        problems += duplicates(groups.map(\.name)).map { "the group name '\($0)' is used twice" }
        for group in groups {
            problems += groupProblems(group)
        }
        return problems
    }

    /// A file with every field given.
    public init(scheme: String, groups: [TestPartsGroup]) {
        self.scheme = scheme
        self.groups = groups
    }

    /// The file read from `data`, the contents of the file at `path` (named in the error).
    public static func decode(_ data: Data, path: String) throws(TestPartsFileError) -> TestPartsFile {
        do {
            return try JSONDecoder().decode(TestPartsFile.self, from: data)
        } catch {
            throw .unreadable(path: path, reason: String(describing: error))
        }
    }

    /// The group named `name`, after the whole file passed ``problems``.
    ///
    /// - Throws: ``TestPartsFileError/invalid(_:)`` when the file breaks a rule, and
    ///   ``TestPartsFileError/unknownGroup(_:known:)`` when no group has that name.
    public func group(named name: String) throws(TestPartsFileError) -> TestPartsGroup {
        let problems = problems
        guard problems.isEmpty else {
            throw .invalid(problems)
        }
        guard let group = groups.first(where: { $0.name == name }) else {
            throw .unknownGroup(name, known: groups.map(\.name))
        }
        return group
    }
}
