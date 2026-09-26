//
//  ResultsArchivePlanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
        #expect(plan(requested: false) == nil)
        #expect(plan(["CI": "true", "GITHUB_ACTIONS": "true"], requested: false) == nil)
    }

    @Test("ON with --archive-results, even with an empty environment")
    func enabledByFlag() {
        #expect(plan() != nil)
    }

    // MARK: - Destination

    @Test("the root is the one fixed location: ~/ci-results/exampleapp — a constant, not a knob")
    func fixedRoot() {
        #expect(plan()?.root == root)
        // No env var moves it.
        #expect(plan(["CI_RESULTS_DIR": "/srv/elsewhere"])?.root == root)
    }

    // MARK: - Run directory naming

    @Test("one directory per run: <run number>-<attempt>")
    func runDirectoryFromGitHub() {
        let plan = plan(["GITHUB_RUN_NUMBER": "212", "GITHUB_RUN_ATTEMPT": "4"])
        #expect(plan?.runDirectory.lastPathComponent == "212-4")
    }

    @Test("a missing attempt still yields a stable name (attempt 1)")
    func runDirectoryWithoutAttempt() {
        #expect(plan(["GITHUB_RUN_NUMBER": "7"])?.runDirectory.lastPathComponent == "7-1")
    }

    @Test("no run number → a sortable UTC timestamp")
    func runDirectoryFallsBackToTimestamp() {
        let name = plan()?.runDirectory.lastPathComponent
        #expect(name?.count == 15) // yyyyMMdd-HHmmss
        #expect(name?.contains("-") == true)
        #expect(name?.allSatisfy { $0.isNumber || $0 == "-" } == true)
    }

    @Test("the run directory sits directly under the root")
    func runDirectoryIsUnderRoot() {
        let plan = plan(["GITHUB_RUN_NUMBER": "9", "GITHUB_RUN_ATTEMPT": "2"])
        #expect(plan?.runDirectory == root.appendingPathComponent("9-2"))
    }

    // MARK: - Files

    @Test("archives exactly this run's own bundle, log and summary, named by label — no globs, no other suite")
    func sources() {
        // Given / When: an archiving plan for one labelled suite.
        let plan = plan(label: "UITests-3D-orbit")

        // Then: its three sources are that label's bundle, raw log and Markdown summary, in that order.
        #expect(plan?.sources == [
            URL(fileURLWithPath: "/repo/build/TestResults-UITests-3D-orbit.xcresult"),
            URL(fileURLWithPath: "/repo/build/xcodebuild-UITests-3D-orbit.log"),
            URL(fileURLWithPath: "/repo/build/TestSummary-UITests-3D-orbit.md")
        ])
    }

    @Test("the run summary is archived at the same path the summary writer uses (TC-75)")
    func archivesTheRunSummary() {
        // Given: the path `armador test` writes the Markdown summary to for this label.
        let written = TestRunSummaryDestinations(label: "Unit-macOS", buildDir: buildDir, environment: [:]).file

        // When: the archive plan for the same label is built.
        let plan = plan(["GITHUB_RUN_NUMBER": "5", "GITHUB_RUN_ATTEMPT": "1"], label: "Unit-macOS")

        // Then: that file is a source, and it lands in the run directory under its own name.
        #expect(plan?.sources.contains(written) == true, "the summary writer's file must be archived")
        #expect(plan?.destination(for: written) == root.appendingPathComponent("5-1/TestSummary-Unit-macOS.md"))
    }

    @Test("the empty label maps to the unlabelled full-run names")
    func sourcesForEmptyLabel() {
        // Given / When: an archiving plan for the unlabelled full run.
        let plan = plan(label: "")

        // Then: the three unlabelled names.
        #expect(plan?.sources.map(\.lastPathComponent) == ["TestResults.xcresult", "xcodebuild.log", "TestSummary.md"])
    }

    @Test("destinations keep the file name in the run dir — a re-run replaces, never accumulates")
    func destinations() {
        // Given / When: an archiving plan for run 5-1's Snapshot suite.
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
        let environment = ["GITHUB_RUN_NUMBER": "5", "GITHUB_RUN_ATTEMPT": "1"]
        let unit = plan(environment, label: "Unit")
        let orbit = plan(environment, label: "UITests-3D-orbit")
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
        let stale = entry("1-1", ageDays: 30)
        let fresh = entry("4-1", ageDays: 1)
        #expect(pruned([stale, fresh]) == [stale.url])
    }

    @Test("the 7-day boundary is inclusive-keep: exactly 7 days survives, a second past it does not")
    func pruneBoundary() {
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
        #expect(pruned([exactly, justPast]) == [justPast.url])
    }

    @Test("never prunes the run currently being archived, however the clock reads")
    func neverPrunesOwnRun() {
        let own = entry("5-1", ageDays: 99)
        #expect(pruned([own]).isEmpty)
    }

    @Test("symlinks are never pruned — pruning must not follow one out of the root")
    func neverPrunesSymlinks() {
        #expect(pruned([entry("1-1", ageDays: 99, isSymbolicLink: true)]).isEmpty)
    }

    @Test("loose files and dot-entries are left alone — only run DIRECTORIES are pruned")
    func onlyRunDirectories() {
        let file = entry("stray.log", ageDays: 99, isDirectory: false)
        let dotted = entry(".DS_Store", ageDays: 99, isDirectory: true)
        #expect(pruned([file, dotted]).isEmpty)
    }

    @Test("nothing outside the archive root is ever a candidate")
    func neverLeavesTheRoot() {
        let sibling = entry("1-1", ageDays: 99, root: "/srv/other")
        let nested = entry("1-1/inner", ageDays: 99)
        #expect(pruned([sibling, nested]).isEmpty)
    }

    @Test("an empty listing prunes nothing")
    func emptyListing() {
        #expect(pruned([]).isEmpty)
    }

    @Test("retention is 7 days")
    func retention() {
        #expect(ResultsArchivePlan.retention == 7 * 24 * 60 * 60)
    }
}
