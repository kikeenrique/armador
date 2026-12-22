//
//  XcsiftBuildForTestingWarningTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The run record of a build-for-testing run that a warning failed, read through the xcsift on PATH the
//  way `armador test` reads it: a recorded main-actor warning on an Objective-C SDK declaration — one
//  `-warnings-as-errors` leaves a warning — at a placeholder path, then xcodebuild's
//  `** TEST BUILD SUCCEEDED **` marker, fed to `TestInvocation.xcsiftSummaryArguments` through
//  `XcodebuildOutputBoundary`. The printed pass's `-W -E` fails the run on that line; these check that
//  the summary pass, which fills the record, the run summary and the PR comment, lists it too.
//
//  xcsift is found on `PATH` as `XcsiftActoolWarningTests` finds it, and the suite is skipped without it.
//

import Foundation
import ReleaseCore
import Testing
@testable import ArmadorCore

/// The first executable `xcsift` on this process's `PATH`, or `nil` when there is none — file scope, not
/// a member, because the suite's own trait reads it and a member there is a circular macro reference.
private let xcsiftOnPath: String? = (ProcessInfo.processInfo.environment["PATH"] ?? "")
    .split(separator: ":")
    .map { "\($0)/xcsift" }
    .first { FileManager.default.isExecutableFile(atPath: $0) }

@Suite("A build-for-testing run that a warning failed lists the warning in its record",
       .enabled(if: xcsiftOnPath != nil,
                "xcsift is not on PATH — run `mise run test`, which puts the pinned xcsift there"))
struct XcsiftBuildForTestingWarningTests {
    /// A real build-for-testing log's warning line, its path moved under `/repo`, then the log's terminal
    /// marker — without it xcsift reports the run incomplete.
    private static let recordedOutput = """
    /repo/Projects/ModuleCoreKit/Tests/ModuleCoreKitTests.swift:29:30: warning: main actor-isolated \
    property 'isActive' can not be referenced from a nonisolated context
    ** TEST BUILD SUCCEEDED **

    """

    private static let products = URL(fileURLWithPath: "/repo/build/Unit-macOS.xctestproducts")

    private static func invocation(mode: TestBuildMode) -> TestInvocation {
        TestInvocation(scheme: "ExampleApp-Tests",
                       destination: "platform=macOS,arch=arm64",
                       workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
                       resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-Build-Unit-macOS.xcresult"),
                       parallel: false,
                       workers: nil,
                       extraArguments: ["-testPlan", "Logic"],
                       mode: mode)
    }

    /// Runs xcsift with `arguments` over ``recordedOutput`` as `XcsiftSummaryPass` does — stdout only,
    /// read whatever the exit code — and parses the document.
    private static func summaryReport(_ arguments: [String]) async throws -> XcsiftTestReport? {
        let input = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("xcsift-build-for-testing-\(UUID().uuidString).log")
        try Data(recordedOutput.utf8).write(to: input)
        defer {
            try? FileManager.default.removeItem(at: input)
        }
        let output: String
        do {
            output = try await Shell.run("xcsift",
                                         arguments,
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false,
                                         input: input,
                                         inputLineFilter: XcodebuildOutputBoundary(afterMarker: .testResults),
                                         timeout: 30)
        } catch let error as CommandError {
            output = error.output
        }
        return XcsiftTestReport.parse(output)
    }

    @Test("the warning that failed a build-for-testing run is in its record, with its file, line and message")
    func buildForTestingRecordListsTheWarning() async throws {
        // Given: the summary pass's flags of a build-for-testing run.
        let arguments = Self.invocation(mode: .buildForTesting(products: Self.products)).xcsiftSummaryArguments

        // When: the recorded log is read with them, and the record's build errors are taken from it the
        // way the run summary takes them — the bundle of a build-only run records no test.
        let report = try #require(try await Self.summaryReport(arguments), "xcsift printed a JSON document")
        let buildErrors = TestRunBuildErrors(bundle: XcresultTestCases([]), report: report, repositoryRoot: "/repo")

        // Then: the warning is the one listed entry, at its repository-relative file and line, and the
        // summary's section shows it.
        let message = "main actor-isolated property 'isActive' can not be referenced from a nonisolated context"
        #expect(buildErrors.recordErrors.map(\.message) == [message], "\(report)")
        #expect(buildErrors.recordErrors.first?.file == "Projects/ModuleCoreKit/Tests/ModuleCoreKitTests.swift")
        #expect(buildErrors.recordErrors.first?.line == 29)
        #expect(buildErrors.lines.contains { $0.contains(message) }, "\(buildErrors.lines)")
        // The record's renderer marks the section of a build-only run, so a reader knows an entry may be
        // a warning.
        let heading = TestRunRecord.buildErrorLines(buildErrors.recordErrors, source: .bundle, buildOnly: true).first
        #expect(heading?.contains(TestRunRecord.buildOnlyWarningsNote) == true, "\(heading ?? "no section")")
    }

    @Test("a running mode's record leaves the warning out — its verdict is xcodebuild's, not the log's")
    func runningModeRecordOmitsTheWarning() async throws {
        // Given: the summary pass's flags of a run that builds and tests.
        let arguments = Self.invocation(mode: .buildAndTest).xcsiftSummaryArguments

        // When: the same recorded log is read with them.
        let report = try #require(try await Self.summaryReport(arguments), "xcsift printed a JSON document")

        // Then: xcsift keeps the line a warning, so no build error is listed — the test above depends on
        // the build-for-testing flags, not on xcsift misreading the line.
        #expect(report.buildErrors.isEmpty, "\(report)")
    }
}
