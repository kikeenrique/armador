//
//  XcsiftCloneFailureTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The failed-test count of the run summary's fallback, read by the real xcsift (gotchas § *xcsift's closing
//  block can say `failed_tests: 0` on a failed run*). A parallel run's clone-form failure line, after the
//  `Test Suite 'All tests' started` header and before `** TEST FAILED **`, is fed to the xcsift on PATH the
//  way the summary pass feeds it: `-f json` through `XcodebuildOutputBoundary`, decoded by
//  `XcsiftTestReport`. A change in xcsift's match of that line, or in its JSON shape, turns these red.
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

    /// The summary pass's document for a log holding `line` between the run's header and its failure marker.
    private static func report(for line: String) async throws -> XcsiftTestReport {
        let log = """
        Test Suite 'All tests' started at 2026-01-01 00:00:00.000.
        \(line)
        ** TEST FAILED **

        """
        let input = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("xcsift-clone-\(UUID().uuidString).log")
        try Data(log.utf8).write(to: input)
        defer {
            try? FileManager.default.removeItem(at: input)
        }
        let output: String
        do {
            output = try await Shell.run("xcsift",
                                         ["-f", "json"],
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false,
                                         input: input,
                                         inputLineFilter: XcodebuildOutputBoundary(),
                                         timeout: 30)
        } catch let error as CommandError {
            output = error.output
        }
        return try #require(XcsiftTestReport.parse(output), "xcsift's output is a document: \(output)")
    }

    @Test("a clone-form failure line that starts its line is counted and named")
    func cleanLineIsCounted() async throws {
        // Given/When: the failure line alone on its line.
        let report = try await Self.report(for: Self.failureLine)

        // Then: one failed test, by its name.
        #expect(report.failedCount == 1)
        #expect(report.failedTests.map(\.test) == ["ExampleTests.testExample()"])
    }

    @Test("a failure line wrapped in a terminal colour sequence is counted too")
    func escapeWrappedLineIsCounted() async throws {
        // Given/When: the same line between an ANSI red and a reset, as a colouring tool leaves it.
        let report = try await Self.report(for: "\u{1B}[31m\(Self.failureLine)\u{1B}[0m")

        // Then: xcsift removes the sequence before matching, so the failure counts.
        #expect(report.failedCount == 1)
    }
}
