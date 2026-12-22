//
//  XcsiftCloneFailureTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The failed-test count of the run summary's fallback, read by the real xcsift (gotchas § *xcsift's closing
//  block can say `failed_tests: 0` on a failed run*). A parallel run's clone-form result lines, before
//  `** TEST FAILED **` or in the block xcodebuild prints after it, are fed to the xcsift on PATH the way
//  the summary pass feeds them: `-f json` through `XcodebuildOutputBoundary`'s test-run form, decoded by
//  `XcsiftTestReport`. A change in xcsift's match of those lines, or in its JSON shape, turns these red.
//
//  Like `XcsiftActoolWarningTests`, the suite is skipped rather than failed when no xcsift is on PATH;
//  that suite checks the binary found is mise.toml's pin.
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// The first executable `xcsift` on this process's `PATH`, or `nil` — file scope, because the suite's
/// own trait reads it and a member there is a circular macro reference.
private let xcsiftOnPath: String? = (ProcessInfo.processInfo.environment["PATH"] ?? "")
    .split(separator: ":")
    .map { "\($0)/xcsift" }
    .first { FileManager.default.isExecutableFile(atPath: $0) }

@Suite("xcsift counts a clone-form test failure line",
       .enabled(if: xcsiftOnPath != nil,
                "xcsift is not on PATH — run `mise run test`, which puts the pinned xcsift there"))
struct XcsiftCloneFailureTests {
    /// A clone-form failure line, as a parallel run on simulator clones prints it.
    private static let failureLine =
        "Test case 'ExampleTests.testExample()' failed on 'Clone 1 of iPhone 17 Pro - ExampleApp (12345)' (0.123 seconds)"

    /// A failed parallel run under via-tuist: no result before the marker, the clone's block after it, then
    /// a Tuist debug line shaped like a compiler error.
    private static let parallelLog = """
    Test Suite 'All tests' started at 2026-01-01 00:00:00.000.
    ** TEST FAILED **

    Testing started
    Test suite 'ExampleTests' started on 'Clone 1 of iPhone - Example (12345)'
    Test case 'ExampleTests/passes()' passed on 'Clone 1 of iPhone - Example (12345)' (0.001 seconds)
    Test case 'ExampleTests/fails()' failed on 'Clone 1 of iPhone - Example (12345)' (0.123 seconds)
    Test case 'ExampleTests/passesToo()' passed on 'Clone 1 of iPhone - Example (12345)' (0.020 seconds)
    Projects/Example/Sources/Example.swift:12:3: error: a commit-message line, not a diagnostic

    """

    /// xcsift's stdout for `log` read through `boundary`, whatever its exit code; a `nil` boundary feeds the
    /// whole log.
    private static func output(for log: String, through boundary: XcodebuildOutputBoundary?) async throws -> String {
        let input = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("xcsift-clone-\(UUID().uuidString).log")
        try Data(log.utf8).write(to: input)
        defer {
            try? FileManager.default.removeItem(at: input)
        }
        do {
            return try await Shell.run("xcsift",
                                       ["-f", "json"],
                                       echo: false,
                                       stream: false,
                                       mergeStandardError: false,
                                       input: input,
                                       inputLineFilter: boundary,
                                       timeout: 30)
        } catch let error as CommandError {
            return error.output
        }
    }

    /// The summary pass's document for `log`.
    private static func report(for log: String,
                               through boundary: XcodebuildOutputBoundary?) async throws -> XcsiftTestReport {
        let output = try await output(for: log, through: boundary)
        return try #require(XcsiftTestReport.parse(output), "xcsift's output is a document: \(output)")
    }

    /// The document for a log holding `line` between the run's header and its failure marker.
    private static func report(forLineBeforeMarker line: String) async throws -> XcsiftTestReport {
        let log = """
        Test Suite 'All tests' started at 2026-01-01 00:00:00.000.
        \(line)
        ** TEST FAILED **

        """
        return try await report(for: log, through: XcodebuildOutputBoundary(afterMarker: .testResults))
    }

    @Test("a clone-form failure line that starts its line is counted and named")
    func cleanLineIsCounted() async throws {
        // Given/When: the failure line alone on its line.
        let report = try await Self.report(forLineBeforeMarker: Self.failureLine)

        // Then: one failed test, by its name.
        #expect(report.failedCount == 1)
        #expect(report.failedTests.map(\.test) == ["ExampleTests.testExample()"])
    }

    @Test("a failure line wrapped in a terminal colour sequence is counted too")
    func escapeWrappedLineIsCounted() async throws {
        // Given/When: the same line between an ANSI red and a reset, as a colouring tool leaves it.
        let report = try await Self.report(forLineBeforeMarker: "\u{1B}[31m\(Self.failureLine)\u{1B}[0m")

        // Then: xcsift removes the sequence before matching, so the failure counts.
        #expect(report.failedCount == 1)
    }

    @Test("a parallel run's results after the marker are counted, and Tuist's line after them is not an error")
    func cloneBlockAfterMarkerIsCounted() async throws {
        // Given/When: the parallel run's log read as `armador test` reads it.
        let report = try await Self.report(for: Self.parallelLog,
                                           through: XcodebuildOutputBoundary(afterMarker: .testResults))

        // Then: the failure is counted and named, the passes are counted, and no build error is listed.
        #expect(report.failedCount == 1)
        #expect(report.failedTests.map(\.test) == ["ExampleTests/fails()"])
        #expect(report.passedCount == 2)
        #expect(report.buildErrors.isEmpty, "\(report)")
    }

    @Test("the build form hides the same results, and the whole log turns Tuist's line into an error")
    func otherReadingsOfTheSameLogAreWrong() async throws {
        // Given/When: the same log cut at the marker, as a build's is, and not cut at all.
        let cut = try await Self.report(for: Self.parallelLog, through: XcodebuildOutputBoundary())
        let whole = try await Self.report(for: Self.parallelLog, through: nil)

        // Then: the cut loses the failure and the passes; with no boundary xcsift reads the debug line as a
        // compiler error. Neither form can stand in for the test run's.
        #expect(cut.failedCount == 0)
        #expect(cut.passedCount == 0)
        #expect(whole.failedCount == 1)
        #expect(whole.buildErrors.count == 1, "\(whole)")
    }
}
