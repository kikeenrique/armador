//
//  TestRunResultsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunResults")
struct TestRunResultsTests {
    /// The fixture's test cases; the parse must succeed.
    private func bundle(_ json: String) throws -> XcresultTestCases {
        try #require(XcresultTestCases(testsJSON: Data(json.utf8)))
    }

    @Test("A green lane's counts come from the bundle, with no Failed table and no expected failures")
    func greenLaneCounts() throws {
        // Given: three passing tests of the macOS unit lane's bundle, and an xcsift report that disagrees.
        let results = try TestRunResults(bundle: bundle(XcresultResultFixtures.greenUnitLane),
                                         report: XcsiftTestReport(passedCount: 99, failedCount: 7),
                                         repositoryRoot: "/repo")

        // When: the counts and tables are rendered.
        let counts = results.countsText

        // Then: the bundle's figures, unmarked, and xcsift's are ignored.
        #expect(counts == "**3 passed · 0 failed** · 0 skipped · 0 expected failures")
        #expect(results.failedTestLines.isEmpty)
        #expect(results.expectedFailureLines.isEmpty)
    }

    @Test("A red lane tables each failed test once: first message, repository-relative file:line, duration")
    func redLaneFailedTable() throws {
        // Given: the scratch package's real bundle — 2 passed, 4 failed, 2 skipped, 2 expected failures.
        let results = try TestRunResults(bundle: bundle(XcresultResultFixtures.redProbeLane),
                                         report: nil,
                                         repositoryRoot: "/repo")

        // When: the counts and the Failed table are rendered.
        let counts = results.countsText
        let table = results.failedTestLines.joined(separator: "\n")

        // Then: the counts equal the bundle summary's, and the four failures are tabled in bundle order.
        #expect(counts == "**2 passed · 4 failed** · 2 skipped · 2 expected failures")
        #expect(table == """
        **Failed tests (4)**

        | Test | Message | Location | Duration |
        |---|---|---|---|
        | FailProbeTests.XCTestProbe testAssertEqualFails | XCTAssertEqual failed: ("1") is not equal to ("2") - one is not two \
        | FailProbe/Tests/FailProbeTests/XCTestProbe.swift:9 | 0.6 s |
        | FailProbeTests.XCTestProbe testTwoFailures | failed - first failure (+1 more) \
        | FailProbe/Tests/FailProbeTests/XCTestProbe.swift:13 | < 0.1 s |
        | FailProbeTests.SwiftTestingProbe expectFails() | Expectation failed: value == 4 value → 3: three is not four \
        | FailProbe/Tests/FailProbeTests/SwiftTestingProbe.swift:13 | < 0.1 s |
        | FailProbeTests.SwiftTestingProbe parameterized(value:) | Expectation failed: value == 1 value → 2 \
        | FailProbe/Tests/FailProbeTests/SwiftTestingProbe.swift:28 | < 0.1 s |

        """)
    }

    @Test("An expected failure is counted separately and listed with its reason, never in the Failed table")
    func expectedFailureExcluded() throws {
        // Given: the scratch package's bundle, whose XCTExpectFailure and withKnownIssue tests are expected failures.
        let results = try TestRunResults(bundle: bundle(XcresultResultFixtures.redProbeLane),
                                         report: nil,
                                         repositoryRoot: "/repo")

        // When: both lists are rendered.
        let failed = results.failedTestLines.joined(separator: "\n")
        let expected = results.expectedFailureLines

        // Then: neither expected test is a failed row; both are listed as expected, with their reasons.
        #expect(!failed.contains("testExpectedFailureOnly"))
        #expect(!failed.contains("knownIssue"))
        #expect(expected == [
            "**Expected failures (2)** — an `XCTExpectFailure` / `withKnownIssue` issue, not a failure",
            "",
            "- FailProbeTests.XCTestProbe testExpectedFailureOnly — known defect — TC-87 shape",
            "- FailProbeTests.SwiftTestingProbe knownIssue() — tracked elsewhere",
            ""
        ])
    }

    @Test("Bundle unreadable: xcsift's counts and failed list, each marked as from the log")
    func unreadableBundleFallsBackToXcsift() {
        // Given: no bundle (a killed run's has no Info.plist) and xcsift's document with one failure.
        let report = XcsiftTestReport(passedCount: 10,
                                      failedCount: 1,
                                      failedTests: [.init(test: "Mod.Suite testX",
                                                          message: "boom",
                                                          file: "/repo/Projects/Mod/Tests/X.swift",
                                                          line: 7,
                                                          duration: 1.34)])
        let results = TestRunResults(bundle: nil, report: report, repositoryRoot: "/repo")

        // When: the counts and the Failed table are rendered.
        let counts = results.countsText
        let failed = results.failedTestLines

        // Then: both carry the fallback note, and no expected-failure claim is made without a bundle.
        #expect(counts == "**10 passed · 1 failed** (from the log — result bundle unreadable)")
        #expect(failed == [
            "**Failed tests (1)** (from the log — result bundle unreadable)",
            "",
            "| Test | Message | Location | Duration |",
            "|---|---|---|---|",
            "| Mod.Suite testX | boom | Projects/Mod/Tests/X.swift:7 | 1.3 s |",
            ""
        ])
        #expect(results.expectedFailureLines.isEmpty)
    }

    @Test("Neither a bundle nor an xcsift document: the counts line says there are no test results")
    func noSourceAtAll() {
        // Given: no bundle and no xcsift document.
        let results = TestRunResults(bundle: nil, report: nil, repositoryRoot: "/repo")

        // When/Then: the counts line says so and there is no table.
        #expect(results.countsText
            == "**no test results** — the `.xcresult` was unreadable and the raw log gave no xcsift summary")
        #expect(results.failedTestLines.isEmpty)
    }

    @Test("A result string none of the four is counted as another result, not dropped")
    func unknownResultCounted() {
        // Given: one passed test and one whose result a future Xcode might spell differently.
        let cases = XcresultTestCases([
            XcresultTestCase(identifierURL: "", identifier: "A/a()", name: "a()", result: "Passed"),
            XcresultTestCase(identifierURL: "", identifier: "A/b()", name: "b()", result: "Mixed")
        ])

        // When: the counts are rendered.
        let counts = TestRunResults(bundle: cases, report: nil, repositoryRoot: "/repo").countsText

        // Then: the total still adds up.
        #expect(XcresultTestCounts(cases).total == 2)
        #expect(counts == "**1 passed · 0 failed** · 0 skipped · 0 expected failures · 1 with another result")
    }
}
