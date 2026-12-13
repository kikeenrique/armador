//
//  ResultsArchivePlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("ResultsArchivePlan")
struct ResultsArchivePlanTests {
    private let buildDir = URL(fileURLWithPath: "/repo/build")
    private let home = URL(fileURLWithPath: "/Users/runner")
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// The fixed archive root under the injected home.
    private var root: URL {
        home.appendingPathComponent("ci-results/exampleapp")
    }

    private func plan(_ environment: [String: String] = [:],
                      requested: Bool = true,
                      label: String = "Unit",
                      now: Date? = nil) -> ResultsArchivePlan? {
        ResultsArchivePlan(requested: requested,
                           environment: environment,
                           label: label,
                           buildDir: buildDir,
                           homeDirectory: home,
                           now: now ?? self.now)
    }

    // MARK: - Activation

    @Test("OFF without the flag — env alone never activates (no sniffing; the invocation decides)")
    func disabledWithoutFlag() {
        // Given: no `--archive-results`, once with CI variables set.
        // When/Then: no plan either way — only the invocation decides.
        #expect(plan(requested: false) == nil)
        #expect(plan(["CI": "true", "GITHUB_ACTIONS": "true"], requested: false) == nil)
    }

    @Test("ON with --archive-results, even with an empty environment")
    func enabledByFlag() {
        // Given/When: the flag and an empty environment. Then: a plan.
        #expect(plan() != nil)
    }

    // MARK: - Destination

    @Test("the root is the one fixed location: ~/ci-results/exampleapp — a constant, not a knob")
    func fixedRoot() {
        // Given/When: a plan with no environment, then one with a would-be override variable.
        // Then: the root is the fixed one both times; no variable moves it.
        #expect(plan()?.root == root)
        #expect(plan(["CI_RESULTS_DIR": "/srv/elsewhere"])?.root == root)
    }

    // MARK: - Run directory naming

    @Test("one directory per run: <run number>-<attempt>")
    func runDirectoryFromGitHub() {
        // Given/When: a plan for run 212, attempt 4.
        let plan = plan(["GITHUB_RUN_NUMBER": "212", "GITHUB_RUN_ATTEMPT": "4"])
        // Then: the run directory is named after both.
        #expect(plan?.runDirectory.lastPathComponent == "212-4")
    }

    @Test("a missing attempt still yields a stable name (attempt 1)")
    func runDirectoryWithoutAttempt() {
        // Given/When: a run number with no attempt. Then: attempt 1 is assumed.
        #expect(plan(["GITHUB_RUN_NUMBER": "7"])?.runDirectory.lastPathComponent == "7-1")
    }

    @Test("no run number → a sortable UTC timestamp")
    func runDirectoryFallsBackToTimestamp() {
        // Given/When: a plan with no GitHub run variables.
        let name = plan()?.runDirectory.lastPathComponent
        // Then: the name is a digits-and-dash timestamp.
        #expect(name?.count == 15) // yyyyMMdd-HHmmss
        #expect(name?.contains("-") == true)
        #expect(name?.allSatisfy { $0.isNumber || $0 == "-" } == true)
    }

    @Test("the run directory sits directly under the root")
    func runDirectoryIsUnderRoot() {
        // Given/When: a plan for run 9, attempt 2.
        let plan = plan(["GITHUB_RUN_NUMBER": "9", "GITHUB_RUN_ATTEMPT": "2"])
        // Then: its directory is a direct child of the root.
        #expect(plan?.runDirectory == root.appendingPathComponent("9-2"))
    }

    // MARK: - Files

    @Test("archives exactly this run's own bundle, log and summary, named by label — no globs, no other suite")
    func sources() {
        // Given/When: an archiving plan for one labelled suite.
        let plan = plan(label: "UITests-3D-orbit")

        // Then: its three sources are that label's bundle, raw log and Markdown summary, in that order.
        #expect(plan?.sources == [
            URL(fileURLWithPath: "/repo/build/TestResults-UITests-3D-orbit.xcresult"),
            URL(fileURLWithPath: "/repo/build/xcodebuild-UITests-3D-orbit.log"),
            URL(fileURLWithPath: "/repo/build/TestSummary-UITests-3D-orbit.md")
        ])
    }

    @Test("the run summary is archived at the same path the summary writer uses")
    func archivesTheRunSummary() {
        // Given: the path `armador test` writes the Markdown summary to for this label.
        let written = TestRunSummaryDestinations(label: "Unit-macOS", buildDir: buildDir).file

        // When: the archive plan for the same label is built.
        let plan = plan(["GITHUB_RUN_NUMBER": "5", "GITHUB_RUN_ATTEMPT": "1"], label: "Unit-macOS")

        // Then: that file is a source, and it lands in the run directory under its own name.
        #expect(plan?.sources.contains(written) == true, "the summary writer's file must be archived")
        #expect(plan?.destination(for: written) == root.appendingPathComponent("5-1/TestSummary-Unit-macOS.md"))
    }

    @Test("the empty label maps to the unlabelled full-run names")
    func sourcesForEmptyLabel() {
        // Given/When: an archiving plan for the unlabelled full run.
        let plan = plan(label: "")

        // Then: the three unlabelled names.
        #expect(plan?.sources.map(\.lastPathComponent) == ["TestResults.xcresult", "xcodebuild.log", "TestSummary.md"])
    }

    @Test("destinations keep the file name in the run dir — a re-run replaces, never accumulates")
    func destinations() {
        // Given/When: an archiving plan for run 5-1's Snapshot suite.
        let plan = plan(["GITHUB_RUN_NUMBER": "5", "GITHUB_RUN_ATTEMPT": "1"], label: "Snapshot")

        // Then: every source keeps its file name directly under the run directory.
        #expect(plan?.destinations == [
            root.appendingPathComponent("5-1/TestResults-Snapshot.xcresult"),
            root.appendingPathComponent("5-1/xcodebuild-Snapshot.log"),
            root.appendingPathComponent("5-1/TestSummary-Snapshot.md")
        ])
    }

    @Test("the several suites of one run share the run dir without colliding (labels are unique)")
    func labelsShareARunDirectory() {
        // Given: one run's environment.
        let environment = ["GITHUB_RUN_NUMBER": "5", "GITHUB_RUN_ATTEMPT": "1"]
        // When: two suites of it plan their archives.
        let unit = plan(environment, label: "Unit")
        let orbit = plan(environment, label: "UITests-3D-orbit")
        // Then: one shared run directory, and no destination in common.
        #expect(unit?.runDirectory == orbit?.runDirectory)
        let disjoint = Set(unit?.destinations ?? []).isDisjoint(with: Set(orbit?.destinations ?? []))
        #expect(disjoint)
    }

    // MARK: - Prune

    private func entry(_ name: String,
                       ageDays: Double,
                       isDirectory: Bool = true,
                       isSymbolicLink: Bool = false,
                       root rootPath: String? = nil) -> ResultsArchivePlan.DirectoryEntry {
        let base = rootPath.map { URL(fileURLWithPath: $0) } ?? root
        return ResultsArchivePlan.DirectoryEntry(url: base.appendingPathComponent(name),
                                                 isDirectory: isDirectory,
                                                 isSymbolicLink: isSymbolicLink,
                                                 modificationDate: now.addingTimeInterval(-ageDays * 86400))
    }

    /// What the plan archiving run `5-1` would delete from that listing.
    private func pruned(_ entries: [ResultsArchivePlan.DirectoryEntry]) -> [URL] {
        let plan = plan(["GITHUB_RUN_NUMBER": "5", "GITHUB_RUN_ATTEMPT": "1"])
        return plan?.pruneCandidates(entries: entries) ?? []
    }

    @Test("run dirs older than 7 days go; younger ones stay")
    func prunesByAge() {
        // Given: a 30-day-old and a 1-day-old run directory.
        let stale = entry("1-1", ageDays: 30)
        let fresh = entry("4-1", ageDays: 1)
        // When/Then: only the old one is pruned.
        #expect(pruned([stale, fresh]) == [stale.url])
    }

    @Test("the 7-day boundary is inclusive-keep: exactly 7 days survives, a second past it does not")
    func pruneBoundary() {
        // Given: one directory exactly at the retention age, one a second past it.
        let exactly = ResultsArchivePlan.DirectoryEntry(
            url: root.appendingPathComponent("2-1"),
            isDirectory: true,
            isSymbolicLink: false,
            modificationDate: now.addingTimeInterval(-ResultsArchivePlan.retention)
        )
        let justPast = ResultsArchivePlan.DirectoryEntry(
            url: root.appendingPathComponent("3-1"),
            isDirectory: true,
            isSymbolicLink: false,
            modificationDate: now.addingTimeInterval(-ResultsArchivePlan.retention - 1)
        )
        // When/Then: only the one past it is pruned.
        #expect(pruned([exactly, justPast]) == [justPast.url])
    }

    @Test("never prunes the run currently being archived, however the clock reads")
    func neverPrunesOwnRun() {
        // Given: the directory of the run being archived, dated long past retention.
        let own = entry("5-1", ageDays: 99)
        // When/Then: it is kept.
        #expect(pruned([own]).isEmpty)
    }

    @Test("symlinks are never pruned — pruning must not follow one out of the root")
    func neverPrunesSymlinks() {
        // Given/When: an old run entry that is a symbolic link. Then: it is kept.
        #expect(pruned([entry("1-1", ageDays: 99, isSymbolicLink: true)]).isEmpty)
    }

    @Test("loose files and dot-entries are left alone — only run DIRECTORIES are pruned")
    func onlyRunDirectories() {
        // Given: an old loose file and an old dot-entry.
        let file = entry("stray.log", ageDays: 99, isDirectory: false)
        let dotted = entry(".DS_Store", ageDays: 99, isDirectory: true)
        // When/Then: neither is pruned.
        #expect(pruned([file, dotted]).isEmpty)
    }

    @Test("nothing outside the archive root is ever a candidate")
    func neverLeavesTheRoot() {
        // Given: an old directory under another root, and one nested below a run directory.
        let sibling = entry("1-1", ageDays: 99, root: "/srv/other")
        let nested = entry("1-1/inner", ageDays: 99)
        // When/Then: neither is pruned.
        #expect(pruned([sibling, nested]).isEmpty)
    }

    @Test("an empty listing prunes nothing")
    func emptyListing() {
        // Given/When: an empty listing. Then: no candidate.
        #expect(pruned([]).isEmpty)
    }

    @Test("retention is 7 days")
    func retention() {
        // Given/When/Then: the retention constant is seven days in seconds.
        #expect(ResultsArchivePlan.retention == 7 * 24 * 60 * 60)
    }
}
