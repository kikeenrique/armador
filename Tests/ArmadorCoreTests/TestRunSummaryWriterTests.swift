//
//  TestRunSummaryWriterTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// Each test works in its own fresh directory, so the suite runs in parallel and reads no environment.
@Suite("TestRunSummaryWriter")
struct TestRunSummaryWriterTests {
    private let manager = FileManager.default
    private let first = "### ✓ success — Unit · iOS\n\nScheme `ExampleApp-Tests`\n"
    private let second = "### ❌ failed — Unit · macOS\n\nScheme `ExampleApp-Tests`\n"

    private func scratchDirectory() throws -> URL {
        let directory = manager.temporaryDirectory.appendingPathComponent("summary-writer-\(UUID().uuidString)")
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func contents(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    @Test("Without a step summary only the two build/ destinations are touched")
    func noStepSummary() throws {
        // Given: a build/ folder and destinations with no step-summary path.
        let build = try scratchDirectory()
        defer { try? manager.removeItem(at: build) }
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: build)

        // When: the summary is written.
        let outcomes = TestRunSummaryWriter.write(markdown: first, to: destinations)

        // Then: the build/ summary is written and nothing else is reported or created.
        #expect(outcomes == [.init(destination: .summary, url: destinations.file, result: .written)])
        #expect(try contents(destinations.file) == first)
        #expect(try manager.contentsOfDirectory(atPath: build.path) == ["TestSummary-Unit.md"])
    }

    @Test("With a step summary the same Markdown is appended, and the line says so")
    func appendsToStepSummary() throws {
        // Given: a step file that does not exist yet, as at a step's first run.
        let build = try scratchDirectory()
        defer { try? manager.removeItem(at: build) }
        let step = build.appendingPathComponent("step_summary_1")
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: build, stepSummaryPath: step.path)

        // When: the summary is written.
        let outcomes = TestRunSummaryWriter.write(markdown: first, to: destinations)

        // Then: both copies hold the same Markdown, and the step line is the `▶ summary:` line.
        #expect(try contents(destinations.file) == first)
        #expect(try contents(step) == first)
        let stepOutcome = try #require(outcomes.last)
        #expect(stepOutcome.result == .written)
        #expect(stepOutcome.line == "▶ summary: appended to GITHUB_STEP_SUMMARY")
    }

    @Test("Appending never truncates: two runs in one step leave two sections, in order")
    func twoRunsAppendTwoSections() throws {
        // Given: a step file already holding another step command's output.
        let build = try scratchDirectory()
        defer { try? manager.removeItem(at: build) }
        let step = build.appendingPathComponent("step_summary_1")
        try Data("earlier\n".utf8).write(to: step)

        // When: two `armador test` passes of the same step write their summaries.
        let iOS = TestRunSummaryDestinations(label: "Unit", buildDir: build, stepSummaryPath: step.path)
        let macOS = TestRunSummaryDestinations(label: "Unit-macOS", buildDir: build, stepSummaryPath: step.path)
        _ = TestRunSummaryWriter.write(markdown: first, to: iOS)
        _ = TestRunSummaryWriter.write(markdown: second, to: macOS)

        // Then: what was there survives and both sections follow it, while each build/ copy holds one run.
        #expect(try contents(step) == "earlier\n" + first + second)
        #expect(try contents(iOS.file) == first)
        #expect(try contents(macOS.file) == second)
    }

    @Test("An unwritable step summary is reported as a warning and the build/ copy is still written")
    func unwritableStepSummary() throws {
        // Given: a step-summary path inside a folder that does not exist.
        let build = try scratchDirectory()
        defer { try? manager.removeItem(at: build) }
        let step = build.appendingPathComponent("missing/step_summary_1")
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: build, stepSummaryPath: step.path)

        // When: the summary is written — the call cannot throw, so the run goes on to its own exit code.
        let outcomes = TestRunSummaryWriter.write(markdown: first, to: destinations)

        // Then: the build/ copy is written and the step append is one failure naming the path.
        #expect(try contents(destinations.file) == first)
        #expect(outcomes.count == 2)
        let stepOutcome = try #require(outcomes.last)
        #expect(stepOutcome.destination == .stepSummary)
        #expect(stepOutcome.isFailure)
        #expect(stepOutcome.line.hasPrefix("⚠︎ test summary: could not append to \(step.path): "))
    }

    @Test("A step summary near the limit gets a truncated section, never more than the limit")
    func truncatesNearTheLimit() throws {
        // Given: a step file that already holds most of a small limit.
        let build = try scratchDirectory()
        defer { try? manager.removeItem(at: build) }
        let step = build.appendingPathComponent("step_summary_1")
        let earlier = String(repeating: "x", count: 50) + "\n"
        try Data(earlier.utf8).write(to: step)
        let notice = StepSummarySection.truncationNotice(summaryFileName: "TestSummary-Unit.md")
        let limit = earlier.utf8.count + notice.utf8.count + 10

        // When: a summary longer than the room left (a 200-row slow-test table) is appended.
        let long = first + (1 ... 200).map { "| Suite test\($0) | \($0) s |\n" }.joined()
        let outcome = TestRunSummaryWriter.append(long, summaryFileName: "TestSummary-Unit.md", to: step, byteLimit: limit)

        // Then: the append is marked truncated, the earlier content survives, and the file is within the limit.
        #expect(outcome.result == .truncated)
        let written = try contents(step)
        #expect(written.hasPrefix(earlier))
        #expect(written.hasSuffix(notice))
        #expect(written.utf8.count <= limit)
    }
}
