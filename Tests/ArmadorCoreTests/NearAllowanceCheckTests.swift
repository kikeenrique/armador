//
//  NearAllowanceCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("NearAllowanceCheck")
struct NearAllowanceCheckTests {
    private let check = NearAllowanceCheck(defaultAllowance: 120)

    private func report(slow: [(String, Double)],
                        failed: [String] = [],
                        flaky: [String] = []) -> XcsiftTestReport {
        XcsiftTestReport(passedCount: slow.count,
                         failedCount: failed.count,
                         failedTests: failed.map { XcsiftTestReport.FailedTest(test: $0) },
                         flakyTests: flaky,
                         slowTests: slow.map { XcsiftTestReport.TimedTest(test: $0.0, duration: $0.1) })
    }

    @Test("The threshold is exactly 70 % of the default allowance: 84 s of 120 s")
    func thresholdIsSeventyPercent() {
        // Given/When/Then: the default allowance armador passes, and a moved one.
        #expect(check.threshold == 84)
        #expect(NearAllowanceCheck(defaultAllowance: 200).threshold == 140)
    }

    @Test("Just under the threshold is not listed", arguments: [83.999, 50, 1])
    func justUnderIsNotListed(duration: Double) {
        // Given: a passing test under 84 s.
        let run = report(slow: [("under", duration)])

        // When/Then: nothing is listed.
        #expect(check.tests(in: run).isEmpty)
    }

    @Test("Exactly at the threshold is not listed — the comparison is strict")
    func exactlyAtIsNotListed() {
        // Given: a passing test at exactly 84 s.
        let run = report(slow: [("at", 84)])

        // When/Then: "exceeded 70 %" means over it, so the test is not listed.
        #expect(check.tests(in: run).isEmpty)
    }

    @Test("Just over the threshold is listed, slowest first")
    func justOverIsListed() {
        // Given: two passing tests over 84 s and one under.
        let run = report(slow: [("over", 84.001), ("far over", 110), ("under", 10)])

        // When: the check runs.
        let listed = check.tests(in: run)

        // Then: both tests over the line are listed, the slower one first.
        #expect(listed.map(\.test) == ["far over", "over"])
    }

    @Test("A failing test over the threshold is NOT listed as near-allowance")
    func failingTestIsNotListed() {
        // Given: a test over 84 s that failed and was not rescued.
        let run = report(slow: [("red", 100)], failed: ["red"])

        // When/Then: only passing tests are warned about.
        #expect(check.tests(in: run).isEmpty)
    }

    @Test("A test rescued by a retry did pass, so it is listed")
    func rescuedTestIsListed() {
        // Given: a test that failed once and passed on retry at 100 s.
        let run = report(slow: [("rescued", 100)], failed: ["rescued"], flaky: ["rescued"])

        // When/Then: the rescued test is the drift this warning exists to show.
        #expect(check.tests(in: run).map(\.test) == ["rescued"])
    }

    @Test("A zero allowance switches the check off")
    func zeroAllowanceIsOff() {
        // Given: `--default-allowance 0`, so xcodebuild got no default allowance.
        let off = NearAllowanceCheck(defaultAllowance: 0)

        // When/Then: there is no threshold, nothing is listed, and the line says why.
        #expect(off.threshold == nil)
        #expect(off.tests(in: report(slow: [("slow", 500)])).isEmpty)
        #expect(off.warningLines(for: nil) == ["▶ near allowance: off (--default-allowance 0)"])
    }

    @Test("The printed lines: a clean run, a listed run, and a run with no xcsift document")
    func warningLines() {
        // Given: a run with nothing near, one with a test at 101.2 s, and no document at all.
        // When: the warning lines are rendered for each.
        let clean = check.warningLines(for: report(slow: [("fast", 2)]))
        let listed = check.warningLines(for: report(slow: [("Suite testSlow", 101.2)]))
        let unknown = check.warningLines(for: nil)

        // Then: each says what the check found, and a listed test carries its share of the allowance.
        #expect(clean == ["✓ near allowance: no passing test over 84 s (70 % of the 120 s default allowance)"])
        #expect(listed == [
            "⚠︎ near allowance: 1 passing test over 84 s (70 % of the 120 s default allowance):",
            "    Suite testSlow — 101.2 s, 84 % of the 120 s default allowance",
            "    (measured against the default; a test that sets its own executionTimeAllowance is not read)"
        ])
        #expect(unknown == ["▶ near allowance: unknown — no xcsift summary could be read"])
    }

    @Test("A test that raises its own allowance is still measured against the default, and the line says so")
    func ownAllowanceIsNamedAsNotRead() {
        // Given: the document-audit UI test at 89.8 s, a test that sets its own 300 s allowance the
        // check cannot see.
        let audit = "DetailWindowUITests testDetailDocumentPassesAuditAtEveryScrollOffset"
        let run = report(slow: [(audit, 89.8)])

        // When: the warning is printed.
        let lines = check.warningLines(for: run)

        // Then: the share names the 120 s default it was measured against, not a bare "the allowance",
        // and the warning closes by saying a test's own allowance is not read.
        #expect(lines.dropFirst().first?.hasSuffix("89.8 s, 75 % of the 120 s default allowance") == true,
                "the share must name which allowance it was measured against")
        #expect(lines.last == NearAllowanceCheck.ownAllowanceNote,
                "the warning must say a test's own allowance is not read")
    }

    @Test("A moved default allowance is the one the share names")
    func shareNamesMovedDefault() {
        // Given: a run with `--default-allowance 200` and a passing test at 150 s.
        let moved = NearAllowanceCheck(defaultAllowance: 200)

        // When: its share is rendered.
        let share = moved.shareText(.init(test: "Suite testSlow", duration: 150))

        // Then: it names the 200 s default it was measured against.
        #expect(share == "150.0 s, 75 % of the 200 s default allowance")
    }
}
