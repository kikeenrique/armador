//
//  TestReportTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestReport")
struct TestReportTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_600)

    private func occurrences(of needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    @Test("An all-green session renders ✅, every run section collapsed, one overview row per run")
    func allGreen() throws {
        // Given: two green runs in one session, the second starting 100 s after the first.
        let records = try [
            TestReportFixtures.record(label: "Logic-a"),
            TestReportFixtures.record(label: "Logic-b", offset: 100, wall: 45)
        ]

        // When: the report is rendered.
        let text = TestReport.markdown(records: records, passes: [], now: now, localBranch: "feature/x")

        // Then: the verdict is green, no section is open, and both runs have a row and a closed section.
        #expect(text.hasPrefix("## Test results — local · feature/x\n"))
        #expect(text.contains("✅ **all 2 runs passed** · wall 2:25 (first start to last end) · finished 2026-09-21 14:15 UTC"))
        #expect(occurrences(of: "<details open>", in: text) == 0)
        #expect(occurrences(of: "<details>", in: text) == 2)
        #expect(text.contains("| ✅ | Logic-a | macos | 12 · 0 · 1 · 0 | 0 | 0:34 | 1:23 |"))
        #expect(text.contains("<summary>✅ Logic-b · macos · 0:45</summary>"))
        #expect(!text.contains("**Passes**"), "no pass was noted, so no Passes table")
        #expect(!text.contains("**Failed"), "an empty section is omitted")
    }

    @Test("A red run renders ❌ and an open section listing each failure with its file:line and attempts")
    func oneRed() throws {
        // Given: one green run and one red run with a failure that took two attempts.
        let records = try [
            TestReportFixtures.record(label: "Logic-a"),
            TestReportFixtures.record(label: "Logic-b", status: "failed", failures: TestReportFixtures.failures(1), offset: 100)
        ]

        // When: the report is rendered.
        let text = TestReport.markdown(records: records, passes: [], now: now)

        // Then: the overall verdict is red, only the red run is open, and its failure is located.
        #expect(text.contains("❌ **1 of 2 runs failed**"))
        #expect(occurrences(of: "<details open>", in: text) == 1)
        #expect(text.contains("<details open>\n<summary>❌ Logic-b · macos · 1:23</summary>"))
        #expect(text.contains("**Failed (1)**"))
        #expect(text.contains("- `Mod.Suite test0` — XCTAssertEqual failed: (\"1\") is not equal to (\"2\") · "
                + "`Projects/Mod/Tests/Suite.swift:10` · 2 attempts"))
        #expect(text.contains("| ❌ | Logic-b | macos | 12 · 1 · 1 · 0 |"))
    }

    @Test("A green run with a flaky test renders ⚠️ and an open section naming the test")
    func flaky() throws {
        // Given: a green run whose bundle confirmed one flaky test.
        let records = try [TestReportFixtures.record(label: "UI", confirmedFlaky: ["Mod.Suite testRetried"])]

        // When: the report is rendered.
        let text = TestReport.markdown(records: records, passes: [], now: now)

        // Then: the verdict warns, states the flaky count, and the section is open and lists it.
        #expect(text.contains("⚠️ **the run passed** · 1 flaky test"))
        #expect(text.contains("<details open>\n<summary>⚠️ UI · macos · 1:23</summary>"))
        #expect(text.contains("**Flaky (1)** — failed, then passed on a retry\n\n- `Mod.Suite testRetried`"))
        #expect(text.contains("| ⚠️ | UI | macos | 12 · 0 · 1 · 0 | 1 |"))
    }

    @Test("An inconclusive pass note renders ⚠️, a Passes table, and opens that run's section even on a red exit")
    func inconclusivePass() throws {
        // Given: a red audit run the task ruled inconclusive, and a green run it ruled passed.
        let records = try [
            TestReportFixtures.record(label: "1a"),
            TestReportFixtures.record(label: "2", status: "failed", failures: TestReportFixtures.failures(1), offset: 90)
        ]
        let passes = [
            TestReportFixtures.pass("1a", .passed, "flows green"),
            TestReportFixtures.pass("2", .inconclusive, "the audit tool failed, not the app")
        ]

        // When: the report is rendered.
        let text = TestReport.markdown(records: records, passes: passes, now: now)

        // Then: the task's verdict wins over the exit code — a warning, not a failure — and is shown.
        #expect(text.contains("⚠️ **all 2 runs passed** · 1 inconclusive pass"))
        #expect(text.contains("**Passes**\n\n| Pass | Verdict | Reason |\n|---|---|---|\n| 1a | ✅ passed | flows green |\n"
                + "| 2 | ⚠️ inconclusive | the audit tool failed, not the app |"))
        #expect(text.contains("<details open>\n<summary>⚠️ 2 · macos · 1:23</summary>"))
        #expect(text.contains("Pass verdict: ⚠️ inconclusive — the audit tool failed, not the app"))
        #expect(occurrences(of: "<details open>", in: text) == 1)
    }

    @Test("A failure list is capped at 20 with a line naming how many more and the raw log")
    func failureCap() throws {
        // Given: a red run with 25 failures.
        let records = try [TestReportFixtures.record(label: "Logic",
                                                     status: "failed",
                                                     failures: TestReportFixtures.failures(25))]

        // When: the report is rendered.
        let text = TestReport.markdown(records: records, passes: [], now: now)

        // Then: 20 are listed, the count is the full one, and the rest are pointed at.
        #expect(text.contains("**Failed (25)**"))
        #expect(text.contains("`Mod.Suite test19`") && !text.contains("`Mod.Suite test20`"))
        #expect(text.contains("… 5 more — see `build/xcodebuild-Logic.log`"))
    }

    @Test("Over the size limit, the slowest list goes first, then the near-allowance list, then the run sections")
    func sizeCap() throws {
        // Given: a red run whose full report is measured.
        let records = try [TestReportFixtures.record(label: "Logic", status: "failed", failures: TestReportFixtures.failures(3))]
        let full = TestReport.markdown(records: records, passes: [], now: now)
        #expect(full.contains("**Slowest**") && full.contains("- `Mod.Suite testSlow` — 12.3 s"))
        #expect(full.contains("- `Mod.Suite testQuick` — < 0.1 s"))

        // When: it is rendered one character under its full size, and with a limit only an overview fits.
        let trimmed = TestReport.markdown(records: records, passes: [], now: now, limit: full.utf16.count - 1)
        let overview = TestReport.markdown(records: records, passes: [], now: now, limit: 900)

        // Then: the first drops the slowest list and keeps the failures; the second keeps only the tables.
        #expect(!trimmed.contains("**Slowest**") && trimmed.contains("**Failed (3)**"))
        #expect(trimmed.utf16.count < full.utf16.count)
        #expect(!overview.contains("<details") && overview.contains("| ❌ | Logic |"))
        #expect(overview.utf16.count <= 900)
    }

    @Test("A real-size session with long messages stays under GitHub's comment limit")
    func commentLimit() throws {
        // Given: 30 red runs, each with 25 failures carrying a 2,000-character message.
        let message = String(repeating: "x", count: 2000)
        let records = try (0 ..< 30).map { index in
            try TestReportFixtures.record(label: "Run-\(index)",
                                          status: "failed",
                                          failures: TestReportFixtures.failures(25, message: message),
                                          offset: Double(index) * 100)
        }

        // When: the report is rendered at the default limit.
        let text = TestReport.markdown(records: records, passes: [], now: now)

        // Then: it fits, and every run still has its overview row.
        #expect(text.utf16.count <= TestReport.commentLimit)
        #expect(records.allSatisfy { text.contains("| ❌ | \($0.label) |") })
    }

    @Test("Run times read m:ss under an hour and h:mm:ss from one, rounded, never negative")
    func clock() {
        // Given/When/Then: seconds render as a clock.
        #expect(TestReport.clock(7) == "0:07")
        #expect(TestReport.clock(59.6) == "1:00")
        #expect(TestReport.clock(754) == "12:34")
        #expect(TestReport.clock(3599) == "59:59")
        #expect(TestReport.clock(3723) == "1:02:03")
        #expect(TestReport.clock(-3) == "0:00")
    }

    @Test("On CI the title carries the short sha and the PR's head branch")
    func ciTitle() throws {
        // Given: a record written on GitHub Actions for a pull request.
        let ci = ["runID": "1", "sha": "1a2b3c4d5e6f", "refName": "12/merge", "headRef": "feature/x"]
        let records = try [TestReportFixtures.record(label: "Logic", ci: ci)]

        // When: the report is rendered, with a local branch that must be ignored.
        let text = TestReport.markdown(records: records, passes: [], now: now, localBranch: "other")

        // Then: the CI run names the commit and branch.
        #expect(text.hasPrefix("## Test results — 1a2b3c4 · feature/x\n"))
    }

    @Test("Off CI without a known branch the title is plain local")
    func localTitle() throws {
        // Given: a local record and no branch.
        let records = try [TestReportFixtures.record(label: "Logic")]

        // When: the report is rendered.
        let text = TestReport.markdown(records: records, passes: [], now: now)

        // Then: the title says local and nothing more; the last line states when it was rendered.
        #expect(text.hasPrefix("## Test results — local\n"))
        #expect(text.contains("_Rendered 2026-09-21 14:23:20 UTC from 1 run record."))
    }

    @Test("A session scope keeps only that session's records and passes; --all keeps every record")
    func scope() throws {
        // Given: two records of this session, one left by an earlier session, and passes for both.
        let records = try [
            TestReportFixtures.record(label: "a", session: "now"),
            TestReportFixtures.record(label: "old", session: "earlier"),
            TestReportFixtures.record(label: "b", session: "now")
        ]
        let passes = TestSessionPasses()
            .appending(TestReportFixtures.pass("a", .passed, "ok"), session: "now")
            .appending(TestReportFixtures.pass("old", .failed, "red"), session: "earlier")

        // When: each scope selects.
        let session = TestReportScope.session("now")
        let all = TestReportScope.all

        // Then: the session excludes the earlier record and its pass; --all keeps everything.
        #expect(session.records(records).map(\.label) == ["a", "b"])
        #expect(session.passes(passes, records: session.records(records)).map(\.label) == ["a"])
        #expect(all.records(records).map(\.label) == ["a", "old", "b"])
        #expect(Set(all.passes(passes, records: records).map(\.label)) == ["a", "old"])
        #expect(TestReportScope.session("none").records(records).isEmpty)
    }

    @Test("The record store reads TestRun*.json, names unreadable ones, and ignores other files")
    func store() throws {
        // Given: a build directory with a record, a corrupt record, a record of another schema, and a summary.
        let dir = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("armador-report-tests-\(UUID().uuidString)")
            .appendingPathComponent("build")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let record = try TestReportFixtures.record(label: "Logic")
        try ArmadorJSON.data(record).write(to: dir.appendingPathComponent("TestRun-Logic.json"))
        try Data("not json".utf8).write(to: dir.appendingPathComponent("TestRun-Broken.json"))
        let future = try #require(String(data: ArmadorJSON.data(record), encoding: .utf8))
            .replacingOccurrences(of: "\"schemaVersion\" : 1", with: "\"schemaVersion\" : 2")
        try Data(future.utf8).write(to: dir.appendingPathComponent("TestRun-Future.json"))
        try Data("# summary".utf8).write(to: dir.appendingPathComponent("TestSummary-Logic.md"))

        // When: the store reads it.
        let contents = TestRunRecordStore(buildDir: dir).read()

        // Then: one record, two unreadable names, and the summary is not considered.
        #expect(contents.records == [record])
        #expect(contents.unreadable == ["TestRun-Broken.json", "TestRun-Future.json"])
        #expect(TestRunRecordStore.isRecordFileName("TestRun.json") && !TestRunRecordStore.isRecordFileName("TestReport.md"))
    }

    @Test("The checkout's branch is read from HEAD; a detached HEAD has none")
    func gitBranch() {
        // Given/When/Then: git's HEAD forms.
        #expect(GitCheckoutBranch.branch(head: "ref: refs/heads/feature/B4-x\n") == "feature/B4-x")
        #expect(GitCheckoutBranch.branch(head: "6616525e0000000000000000000000000000000\n") == nil)
    }
}
