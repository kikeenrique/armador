//
//  CICommentTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("CIComment")
struct CICommentTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_600)
    private let sha = "1a2b3c4d5e6f7a8b"

    private func job(_ workflow: String,
                     _ name: String,
                     attempt: Int = 1,
                     status: String? = "success") -> CICommentJob {
        CICommentJob(workflow: workflow,
                     name: name,
                     attempt: attempt,
                     logURL: "https://github.com/owner/repo/actions/runs/1/job/\(attempt)",
                     jobStatus: status)
    }

    private func own(_ job: CICommentJob,
                     _ records: [TestRunRecord],
                     passes: [TestSessionPass] = []) -> (TestReportDetail) -> CICommentSection {
        { detail in CIComment.jobSection(job: job, records: records, passes: passes, detail: detail) }
    }

    /// `job`'s section merged into `existing`, on branch `b`.
    private func merge(_ existing: String?,
                       _ job: CICommentJob,
                       _ records: [TestRunRecord],
                       limit: Int = TestReport.commentLimit) -> String {
        CIComment.merge(existing: existing, own: own(job, records), sha: sha, branch: "b", now: now, limit: limit)
    }

    private func greenRecords() throws -> [TestRunRecord] {
        try [
            TestReportFixtures.record(label: "Unit"),
            TestReportFixtures.record(label: "Unit-macOS", offset: 100, wall: 45)
        ]
    }

    private func redRecords() throws -> [TestRunRecord] {
        try [TestReportFixtures.record(label: "Snapshot",
                                       status: "failed",
                                       failures: TestReportFixtures.failures(1),
                                       confirmedFlaky: ["Mod.Suite testRetried"])]
    }

    @Test("A first post renders the title, the verdict, one overview row and the job's section")
    func create() throws {
        // Given: no comment yet, and a green push job with two runs.
        let push = job("push", "Build & Unit Tests")

        // When: its section is merged into nothing.
        let body = try CIComment.merge(existing: nil, own: own(push, greenRecords()), sha: sha, branch: "feature/x", now: now)

        // Then: the comment carries the short sha and branch, a green verdict, the row and the section.
        #expect(body.hasPrefix("## CI results — 1a2b3c4 · feature/x\n\n✅ **the job passed** · updated 2026-09-21 14:23 UTC\n"))
        #expect(body.contains("| ✅ | push / Build & Unit Tests | 1 | 24 · 0 · 2 · 0 | 0 | 2:25 | "
                + "[log](https://github.com/owner/repo/actions/runs/1/job/1) |"))
        #expect(body.contains("### push / Build & Unit Tests\n✅ **passed** · attempt 1 · tests 24 · 0 · 2 · 0 · 0 flaky · "
                + "wall 2:25 · [job log](https://github.com/owner/repo/actions/runs/1/job/1)\n"))
        #expect(body.contains("<summary>✅ Unit · macos · 1:23</summary>"), "the slice-B run sections follow")
        #expect(!body.contains("<!--"), "no hidden markers")
    }

    @Test("The overview's time column is named for the test runs, and the legend says it is not the job's duration")
    func overviewTimeColumn() throws {
        // Given: no comment yet, and a green push job with two runs.
        let push = job("push", "Build & Unit Tests")

        // When: its section is merged into nothing.
        let body = try CIComment.merge(existing: nil, own: own(push, greenRecords()), sha: sha, branch: "b", now: now)

        // Then: the header names the column `Test runs`, never `Wall`, and the legend explains what it sums.
        #expect(body.contains("\n| | Job | Attempt | Tests | Flaky | Test runs | Log |\n|---|---|---|---|---|---|---|\n"))
        #expect(!body.contains("| Wall |"), "the job's test time is not the job's wall clock")
        #expect(body.contains("_Tests: passed · failed · skipped · expected failures. A job is added here when it "
                + "finishes; a re-run replaces its section. Test runs: the wall time of the job's test runs, "
                + "not the job's duration._"))
    }

    @Test("A second job adds its section, keeps the first byte for byte, and the overview gains its row")
    func keepOthers() throws {
        // Given: the push job's comment.
        let pushBody = try CIComment.merge(existing: nil,
                                           own: own(job("push", "Build & Unit Tests"), greenRecords()),
                                           sha: sha,
                                           branch: "feature/x",
                                           now: now)
        let pushSection = try #require(CIComment.sections(in: pushBody).first)

        // When: a red PR-lane job posts into it.
        let body = try CIComment.merge(existing: pushBody,
                                       own: own(job("pull-request", "Tests (iOS)", status: "failure"), redRecords()),
                                       sha: sha,
                                       branch: "feature/x",
                                       now: now)

        // Then: both sections are there in workflow order, the push one unchanged, and the verdict is red.
        let sections = CIComment.sections(in: body)
        #expect(sections.map(\.key.name) == ["pull-request / Tests (iOS)", "push / Build & Unit Tests"])
        #expect(sections.last == pushSection)
        #expect(body.contains("❌ **1 of 2 jobs failed** · 1 flaky test · updated"))
        #expect(body.contains("| ❌ | pull-request / Tests (iOS) | 1 | 12 · 1 · 1 · 0 | 1 | 1:23 |"))
        #expect(body.contains("| ✅ | push / Build & Unit Tests | 1 |"))
    }

    @Test("A re-run replaces only its own section, shows its attempt, and regenerates the row")
    func rerun() throws {
        // Given: a comment with a red iOS job at attempt 1 and a green push job.
        var body = try CIComment.merge(existing: nil,
                                       own: own(job("push", "Build & Unit Tests"), greenRecords()),
                                       sha: sha,
                                       branch: "feature/x",
                                       now: now)
        body = try CIComment.merge(existing: body,
                                   own: own(job("pull-request", "Tests (iOS)"), redRecords()),
                                   sha: sha,
                                   branch: "feature/x",
                                   now: now)
        let pushSection = try #require(CIComment.sections(in: body).last)

        // When: the iOS job is re-run green as attempt 2.
        let rerun = try CIComment.merge(existing: body,
                                        own: own(job("pull-request", "Tests (iOS)", attempt: 2), greenRecords()),
                                        sha: sha,
                                        branch: "feature/x",
                                        now: now)

        // Then: one iOS section, at attempt 2 and green; the push section is untouched; the verdict is green.
        let sections = CIComment.sections(in: rerun)
        #expect(sections.count == 2)
        #expect(sections.first?.status?.attempt == 2 && sections.first?.status?.verdict == .passed)
        #expect(sections.last == pushSection)
        #expect(rerun.contains("| ✅ | pull-request / Tests (iOS) | 2 |"))
        #expect(rerun.contains("✅ **all 2 jobs passed**"))
        #expect(!rerun.contains("**Failed"))
    }

    @Test("The status line reads back into the figures it was rendered from")
    func statusRoundTrip() {
        // Given: a status with every part, one with other results, and one without a log link.
        let full = CICommentStatus(verdict: .failed,
                                   attempt: 3,
                                   tests: "118 · 1 · 0 · 0",
                                   flaky: 2,
                                   wall: "21:04",
                                   logURL: "https://github.com/o/r/actions/runs/9/job/8")
        let other = CICommentStatus(verdict: .warning,
                                    attempt: 1,
                                    tests: "5 · 0 · – · – · 1 other",
                                    flaky: 0,
                                    wall: "1:02:03",
                                    logURL: nil)

        // When: each is rendered and parsed back.
        let parsed = [full, other].map { CICommentStatus(line: $0.line) }

        // Then: the parse is the inverse of the render; a line of another shape does not read.
        #expect(parsed == [full, other])
        #expect(full.line == "❌ **failed** · attempt 3 · tests 118 · 1 · 0 · 0 · 2 flaky · wall 21:04 · "
            + "[job log](https://github.com/o/r/actions/runs/9/job/8)")
        #expect(CICommentStatus(line: "✅ all good") == nil)
    }

    @Test("A job that failed outside its tests is red; a job with no run record says so and warns")
    func jobWithoutTests() {
        // Given: a job red before any test ran, and one green with no record.
        let red = own(job("pull-request", "Tests (visionOS)", status: "failure"), [])(.full)
        let empty = CIComment.jobSection(job: job("pull-request", "Tests (macOS)"), records: [], passes: [], detail: .full)

        // When/Then: the red one is ❌ with no results; the empty one is ⚠️; both explain themselves.
        #expect(red.status?.verdict == .failed && red.status?.tests == "no results")
        #expect(red.text.contains("_The job failed outside its test runs — the job log names the step._"))
        #expect(empty.status?.verdict == .warning)
        #expect(empty.text.contains("_No test run recorded in this job"))
    }

    @Test("A hand-edited status line keeps its job's row, with unknown cells")
    func unreadableStatus() throws {
        // Given: a comment whose push section's status line was edited by hand.
        let body = try CIComment.merge(existing: nil,
                                       own: own(job("push", "Build & Unit Tests"), greenRecords()),
                                       sha: sha,
                                       branch: "b",
                                       now: now)
        let edited = body.replacingOccurrences(of: "✅ **passed** · attempt 1", with: "looks fine to me")

        // When: another job merges in.
        let merged = try CIComment.merge(existing: edited,
                                         own: own(job("pull-request", "Tests (iOS)"), greenRecords()),
                                         sha: sha,
                                         branch: "b",
                                         now: now)

        // Then: the edited section keeps a row, and counts as a warning.
        #expect(merged.contains("| ? | push / Build & Unit Tests | – | – | – | – | – |"))
        #expect(merged.contains("⚠️ **all 2 jobs passed**"))
    }

    @Test("Sections read from a CRLF body and from their visible headings only")
    func parse() {
        // Given: a body with CRLF line ends, a non-section `###` line, and trailing blank lines.
        let body = "## CI results — 1a2b3c4 · b\r\n\r\n### not a section\r\n### push / A\r\nline\r\n\r\n"
            + "### pull-request / B\r\nother\r\n\r\n\r\n"

        // When: it is split.
        let sections = CIComment.sections(in: body)

        // Then: two sections, each trimmed; a heading without ` / ` is not one.
        #expect(sections == [
            CICommentSection(key: .init(workflow: "push", job: "A"), text: "### push / A\nline"),
            CICommentSection(key: .init(workflow: "pull-request", job: "B"), text: "### pull-request / B\nother")
        ])
    }

    @Test("Over the limit, the posting job's section shrinks first, and the others keep every byte")
    func shrinkOwnFirst() throws {
        // Given: a comment with a green push section, and a red job with many long failures.
        let pushBody = try CIComment.merge(existing: nil,
                                           own: own(job("push", "Build & Unit Tests"), greenRecords()),
                                           sha: sha,
                                           branch: "b",
                                           now: now)
        let pushSection = try #require(CIComment.sections(in: pushBody).first)
        let message = String(repeating: "x", count: 2000)
        let records = try (0 ..< 4).map { index in
            try TestReportFixtures.record(label: "Run-\(index)",
                                          status: "failed",
                                          failures: TestReportFixtures.failures(20, message: message))
        }

        // When: it merges under a limit its full section cannot meet.
        let body = CIComment.merge(existing: pushBody,
                                   own: own(job("pull-request", "Tests (iOS)"), records),
                                   sha: sha,
                                   branch: "b",
                                   now: now,
                                   limit: 40000)

        // Then: it fits, its failures are cut to the compact level, and the push section is intact.
        #expect(body.utf16.count <= 40000)
        #expect(body.contains("… 15 more — see `build/xcodebuild-Run-0.log`"))
        #expect(CIComment.sections(in: body).contains(pushSection))
    }

    @Test("When shrinking the own section is not enough, the others condense to their status line, rows kept")
    func condenseOthers() throws {
        // Given: three jobs' sections already in the comment, each large.
        let message = String(repeating: "y", count: 1500)
        let big = try [TestReportFixtures.record(label: "Big",
                                                 status: "failed",
                                                 failures: TestReportFixtures.failures(20, message: message))]
        var body: String?
        for name in ["Tests (iOS)", "Tests (macOS)", "Tests (visionOS)"] {
            body = merge(body, job("pull-request", name), big)
        }

        // When: a fourth job merges in under a limit only condensed sections meet.
        let merged = try CIComment.merge(existing: body,
                                         own: own(job("push", "Build & Unit Tests"), greenRecords()),
                                         sha: sha,
                                         branch: "b",
                                         now: now,
                                         limit: 20000)

        // Then: it fits, every job keeps its row and status line, and a condensed section says so,
        // naming the run summary file that still has the details.
        #expect(merged.utf16.count <= 20000)
        let sections = CIComment.sections(in: merged)
        #expect(sections.count == 4 && sections.allSatisfy { $0.status != nil })
        #expect(merged.contains(CICommentSection.condensedNote))
        #expect(CICommentSection.condensedNote.contains("`build/TestSummary-<label>.md`"),
                "the note points at the run summary armador writes, not at a step summary it no longer writes")
        for name in ["Tests (iOS)", "Tests (macOS)", "Tests (visionOS)"] {
            #expect(merged.contains("| ❌ | pull-request / \(name) | 1 |"))
        }
    }

    @Test("Combining two comments of one commit keeps every section, the later attempt winning a shared one")
    func combine() throws {
        // Given: two comments created in a race, both carrying the iOS job (attempts 1 and 2), one the push job.
        let older = try merge(nil, job("pull-request", "Tests (iOS)", attempt: 2), greenRecords())
        let newer = try merge(nil, job("pull-request", "Tests (iOS)"), redRecords())
        let push = try merge(newer, job("push", "Build & Unit Tests"), greenRecords())

        // When: they are combined, oldest first.
        let body = CIComment.combine(bodies: [older, push], sha: sha, branch: "b", now: now)

        // Then: both jobs, the iOS one at attempt 2.
        let sections = CIComment.sections(in: body)
        #expect(sections.map(\.key.name) == ["pull-request / Tests (iOS)", "push / Build & Unit Tests"])
        #expect(sections.first?.status?.attempt == 2)
    }
}
