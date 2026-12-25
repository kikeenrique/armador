//
//  ShowcaseExportDecisionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// When `armador showcase` exports the result bundle on disk, and what it says when it does not.
@Suite("Showcase — whether a canvas exports the bundle on disk")
struct ShowcaseExportDecisionTests {
    private let label = "Showcase-macos"

    @Test("a bundle this run wrote is exported, whether the flow was green or red", arguments: ["success", "failed"])
    func thisRunsBundle(status: String) throws {
        // Given: an earlier run's record, and the one this run replaced it with.
        let before = try TestReportFixtures.record(label: label)
        let after = try TestReportFixtures.record(label: label,
                                                  status: status,
                                                  failures: status == "success" ? [] : TestReportFixtures.failures(1),
                                                  offset: 14400)

        // When: the canvas decides, after an earlier run and on its first run ever.
        let rerun = ShowcaseExportDecision.decide(recordBefore: before, recordAfter: after, bundleExists: true)
        let first = ShowcaseExportDecision.decide(recordBefore: nil, recordAfter: after, bundleExists: true)

        // Then: both export, with no line about skipping.
        #expect(rerun == .export)
        #expect(first == .export)
        #expect(rerun.skipLine(for: .macOS) == nil)
    }

    @Test("a bundle an earlier run left on disk is not exported, and the line says the flow did not run")
    func earlierRunsBundle() throws {
        // Given: a record the flow left as it was, because it stopped before it started.
        let record = try TestReportFixtures.record(label: label)

        // When: the canvas decides with the earlier bundle still on disk.
        let decision = ShowcaseExportDecision.decide(recordBefore: record, recordAfter: record, bundleExists: true)

        // Then: nothing is exported, and the line gives the canvas and the reason.
        #expect(decision == .flowDidNotRun)
        #expect(decision.skipLine(for: .macOS)
            == "showcase macos: nothing exported, the flow did not run; the canvas's folder is unchanged")
    }

    @Test("a bundle with no run record is not exported: nothing proves this run wrote it")
    func bundleWithoutRecord() {
        // Given/When: a bundle on disk and no record on either side of the flow.
        let decision = ShowcaseExportDecision.decide(recordBefore: nil, recordAfter: nil, bundleExists: true)

        // Then: it counts as an earlier run's.
        #expect(decision == .flowDidNotRun)
    }

    @Test("with no bundle nothing is exported, and the line tells a flow that ran from one that did not")
    func noBundle() throws {
        // Given: a record this run wrote, and no bundle on disk.
        let after = try TestReportFixtures.record(label: label, status: "failed")

        // When: the canvas decides for a flow that ran and for one that never started.
        let ran = ShowcaseExportDecision.decide(recordBefore: nil, recordAfter: after, bundleExists: false)
        let neverStarted = ShowcaseExportDecision.decide(recordBefore: after, recordAfter: after, bundleExists: false)

        // Then: neither exports, and each names its own reason.
        #expect(ran == .noResultBundle)
        #expect(neverStarted == .flowDidNotRun)
        #expect(ran.skipLine(for: .iPhonePortrait)
            == "showcase iphone-portrait: nothing exported, the flow wrote no result bundle; the canvas's folder is unchanged")
    }
}
