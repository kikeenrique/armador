//
//  TestRunConsoleLinesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunConsoleLines")
struct TestRunConsoleLinesTests {
    /// A bundle of `failed` failing tests `ExampleTests.testExample1()` … with a location each, then
    /// `passed` passing ones.
    private func bundle(failed: Int, passed: Int = 0) -> XcresultTestCases {
        let failures = (0 ..< failed).map { $0 + 1 }.map { index in
            XcresultTestCase(identifierURL: "test://com.apple.xcode/Example/ExampleTests/ExampleTests/testExample\(index)()",
                             identifier: "ExampleTests/testExample\(index)()",
                             name: "testExample\(index)()",
                             result: XcresultTestCase.failedResult,
                             failureMessages: [XcresultFailureMessage(message: "failed",
                                                                      file: "/repo/Tests/ExampleTests.swift",
                                                                      line: index)])
        }
        let passes = (0 ..< passed).map { index in
            XcresultTestCase(identifierURL: "test://com.apple.xcode/Example/ExampleTests/ExampleTests/testPass\(index)()",
                             identifier: "ExampleTests/testPass\(index)()",
                             name: "testPass\(index)()",
                             result: XcresultTestCase.passedResult)
        }
        return XcresultTestCases(failures + passes)
    }

    @Test("A bundle with 3 failed tests and an xcsift report counting 0: the lines state 3 failed and name all three")
    func bundleOverridesXcsiftZero() {
        // Given: a bundle recording 41 passed and 3 failed, and xcsift's report counting no failure.
        let results = TestRunResults(bundle: bundle(failed: 3, passed: 41),
                                     report: XcsiftTestReport(passedCount: 41, failedCount: 0),
                                     repositoryRoot: "/repo")

        // When: the console lines are built.
        let lines = TestRunConsoleLines(results: results).lines

        // Then: the bundle's counts, then each failed test with its repository-relative location.
        #expect(lines == [
            "▶ results (result bundle): 41 passed · 3 failed · 0 skipped",
            "  ✗ ExampleTests.ExampleTests testExample1() — Tests/ExampleTests.swift:1",
            "  ✗ ExampleTests.ExampleTests testExample2() — Tests/ExampleTests.swift:2",
            "  ✗ ExampleTests.ExampleTests testExample3() — Tests/ExampleTests.swift:3"
        ])
    }

    @Test("31 failed tests: 30 are named, then one closing '… and 1 more' line")
    func failedListIsBounded() {
        // Given: a bundle with one failure more than the summary's failed-test limit.
        let results = TestRunResults(bundle: bundle(failed: TestRunSummary.failedTestLimit + 1),
                                     report: nil,
                                     repositoryRoot: "/repo")

        // When: the console lines are built.
        let lines = TestRunConsoleLines(results: results).lines

        // Then: the counts line, 30 names, and the rest counted.
        #expect(lines.count == 1 + TestRunSummary.failedTestLimit + 1)
        #expect(lines.first == "▶ results (result bundle): 0 passed · 31 failed · 0 skipped")
        #expect(lines.last == "  … and 1 more")
        #expect(lines[TestRunSummary.failedTestLimit].contains("testExample30()"))
    }

    @Test("An unreadable bundle: the counts line says the figures are xcsift's, and its failed list is named")
    func unreadableBundleFallback() {
        // Given: no bundle, and xcsift's report of one failure without a location.
        let report = XcsiftTestReport(passedCount: 5,
                                      failedCount: 1,
                                      failedTests: [XcsiftTestReport.FailedTest(test: "ExampleTests.testExample()")])
        let results = TestRunResults(bundle: nil, report: report, repositoryRoot: "/repo")

        // When: the console lines are built.
        let lines = TestRunConsoleLines(results: results).lines

        // Then: the fallback wording, and the name with no location.
        #expect(lines == [
            "▶ results (xcsift's reading of the log — result bundle unreadable): 5 passed · 1 failed",
            "  ✗ ExampleTests.testExample()"
        ])
    }

    @Test("Neither source: one line saying there are no figures")
    func noSource() {
        // Given: no bundle and no xcsift document.
        let results = TestRunResults(bundle: nil, report: nil, repositoryRoot: "/repo")

        // When/Then: the one line says so.
        #expect(TestRunConsoleLines(results: results).lines == [
            "▶ results: none — the result bundle was unreadable and the log gave no xcsift summary"
        ])
    }

    @Test("A green run prints the counts line only")
    func greenRunCountsOnly() {
        // Given: a bundle of passing tests, and an xcsift report that agrees on 0 failed.
        let results = TestRunResults(bundle: bundle(failed: 0, passed: 3),
                                     report: XcsiftTestReport(passedCount: 3, failedCount: 0),
                                     repositoryRoot: "/repo")

        // When: the console lines are built.
        let console = TestRunConsoleLines(results: results)

        // Then: one counts line and no warning.
        #expect(console.lines == ["▶ results (result bundle): 3 passed · 0 failed · 0 skipped"])
        #expect(console.disagreementWarning == nil)
    }

    @Test("A build-for-testing run prints nothing: it runs no test")
    func buildOnlyPrintsNothing() {
        // Given: a build-for-testing run, whose bundle holds no test.
        let results = TestRunResults(bundle: XcresultTestCases([]),
                                     report: XcsiftTestReport(failedCount: 1),
                                     repositoryRoot: "/repo")

        // When: the console lines are built.
        let console = TestRunConsoleLines(results: results, buildOnly: true)

        // Then: no line and no warning.
        #expect(console.lines.isEmpty)
        #expect(console.disagreementWarning == nil)
    }

    @Test("A long test name is cut like a summary cell")
    func longNameIsBounded() {
        // Given: xcsift's fallback list with one name longer than a summary cell, spanning two lines.
        let name = String(repeating: "x", count: TestRunSummary.cellCharacterLimit) + "\nmore"
        let report = XcsiftTestReport(failedCount: 1, failedTests: [XcsiftTestReport.FailedTest(test: name)])
        let results = TestRunResults(bundle: nil, report: report, repositoryRoot: "/repo")

        // When: the console lines are built.
        let line = TestRunConsoleLines(results: results).lines[1]

        // Then: one line, cut at the cell limit with an ellipsis.
        #expect(!line.contains("\n"))
        #expect(line == "  ✗ " + String(repeating: "x", count: TestRunSummary.cellCharacterLimit - 1) + "…")
    }

    @Test("xcsift's failed count differing from the bundle's prints one warning")
    func disagreementWarns() {
        // Given: a bundle recording 3 failed tests, and xcsift counting 0.
        let results = TestRunResults(bundle: bundle(failed: 3),
                                     report: XcsiftTestReport(failedCount: 0),
                                     repositoryRoot: "/repo")

        // When/Then: the warning names both figures.
        #expect(TestRunConsoleLines(results: results).disagreementWarning
            == "⚠︎ xcsift counted 0 failed tests; the result bundle records 3")
    }

    @Test("Test runners that failed to install are named as runners, not tests, by their name or their message")
    func runnerErrorsAreNamed() {
        // Given: a passing test, a runner known by its entry's name, one known by its message only, and
        // xcsift counting no failure.
        let install = XcresultFailureMessage(message: "Failed to install or launch the test runner. (Underlying Error: …)")
        let byName = XcresultTestCase(identifierURL: "",
                                      identifier: "ExampleUITests-Runner encountered an error",
                                      name: "ExampleUITests-Runner encountered an error",
                                      result: XcresultTestCase.failedResult)
        let byMessage = XcresultTestCase(identifierURL: "",
                                         identifier: "ExampleHostUITests",
                                         name: "ExampleHostUITests",
                                         result: XcresultTestCase.failedResult,
                                         failureMessages: [install])
        let results = TestRunResults(bundle: XcresultTestCases(bundle(failed: 0, passed: 1).all + [byName, byMessage]),
                                     report: XcsiftTestReport(passedCount: 1, failedCount: 0),
                                     repositoryRoot: "/repo")

        // When/Then: the warning says what the two are and where to look.
        #expect(TestRunConsoleLines(results: results).disagreementWarning
            == "⚠︎ xcsift counted 0 failed tests; the result bundle records 2 — 2 of them are test runners that could "
            + "not be installed or launched, not tests: look at which targets the test plan lists for this platform, "
            + "or select them with -only-testing:<target>")
    }

    @Test("A runner error beside a failed test is counted apart from it")
    func runnerErrorBesideAFailedTest() {
        // Given: one failed test and one runner error, with xcsift counting neither.
        let runner = XcresultTestCase(identifierURL: "",
                                      identifier: "ExampleUITests-Runner encountered an error",
                                      name: "ExampleUITests-Runner encountered an error",
                                      result: XcresultTestCase.failedResult)
        let results = TestRunResults(bundle: XcresultTestCases(bundle(failed: 1).all + [runner]),
                                     report: XcsiftTestReport(failedCount: 0),
                                     repositoryRoot: "/repo")

        // When: the warning is built.
        let warning = TestRunConsoleLines(results: results).disagreementWarning

        // Then: one of the two is a runner.
        #expect(warning?.hasPrefix("⚠︎ xcsift counted 0 failed tests; the result bundle records 2 — 1 of them is a test "
                + "runner that could not be installed or launched, not a test: ") == true)
    }

    @Test("Equal failed counts print no warning, even when the passed counts differ")
    func agreementIsSilent() {
        // Given: both sources counting 2 failed, but xcsift's passed count off.
        let results = TestRunResults(bundle: bundle(failed: 2, passed: 10),
                                     report: XcsiftTestReport(passedCount: 7, failedCount: 2),
                                     repositoryRoot: "/repo")

        // When/Then: no warning — the passed count is not compared.
        #expect(TestRunConsoleLines(results: results).disagreementWarning == nil)
    }

    @Test("An unreadable bundle prints no warning: the figures already are xcsift's")
    func unreadableBundleIsSilent() {
        // Given: no bundle, and xcsift counting 1 failed.
        let results = TestRunResults(bundle: nil, report: XcsiftTestReport(failedCount: 1), repositoryRoot: "/repo")

        // When/Then: nothing to compare.
        #expect(TestRunConsoleLines(results: results).disagreementWarning == nil)
    }
}
