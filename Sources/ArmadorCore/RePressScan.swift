//
//  RePressScan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The outcome of reading every UI test's activities in the lane's `.xcresult` for TC-89 re-presses
//  (``RePressActivities``): which tests re-pressed, and whether the scan read every UI test. Only UI
//  tests are read — one `xcresulttool` call per test, ~0.04 s each measured on the 3D UI bundle — so a
//  unit lane costs nothing; the executable (`RePressScanPass`) bounds the whole scan with a time budget
//  and says so when it runs out. Pure.
//

import Foundation

public struct RePressScan: Sendable, Equatable {
    /// No UI test to read — nothing is printed or rendered.
    public static let none = RePressScan(uiTestCount: 0, scannedCount: 0, rePressed: [])

    /// How many UI tests the bundle holds; `0` for a unit lane or an unreadable bundle.
    public let uiTestCount: Int
    /// How many of them were read.
    public let scannedCount: Int
    /// The tests that recorded at least one re-press, in bundle order.
    public let rePressed: [RePressedTest]

    public var isComplete: Bool {
        scannedCount >= uiTestCount
    }

    /// The lines printed after the run: one per re-pressed test, plus one when the scan ran out of time.
    public var lines: [String] {
        rePressed.map(\.line) + (isComplete ? [] : [incompleteText])
    }

    /// The run summary's "Re-pressed segments" section; empty when the lane has no UI test.
    public var markdownLines: [String] {
        guard uiTestCount > 0 else {
            return []
        }
        let tail = isComplete ? [] : ["_\(incompleteText)._", ""]
        guard !rePressed.isEmpty else {
            return ["Re-pressed segments: none (\(scannedCount) UI tests read, TC-89).", ""] + tail
        }
        return [
            "**Re-pressed segments (\(rePressed.count))** — a segment press that did not commit, repeated inside "
                + "one attempt (TC-89)",
            ""
        ]
            + rePressed.map { "- \(TestRunSummary.cell($0.test)) — \($0.pressText)" }
            + [""]
            + tail
    }

    var incompleteText: String {
        "⚠︎ re-press scan incomplete: \(scannedCount) of \(uiTestCount) UI tests read before the time budget ran out"
    }

    public init(uiTestCount: Int, scannedCount: Int, rePressed: [RePressedTest]) {
        self.uiTestCount = uiTestCount
        self.scannedCount = scannedCount
        self.rePressed = rePressed
    }
}
