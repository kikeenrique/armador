//
//  RePressScanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("RePressScan")
struct RePressScanTests {
    private let modeBar = XcresultFixtures.modeBarXcsiftName

    @Test("A re-pressed test prints one line and a summary section with its press count")
    func rePressedListed() {
        // Given: a complete scan of 12 UI tests, one of which re-pressed twice.
        let scan = RePressScan(uiTestCount: 12, scannedCount: 12, rePressed: [.init(test: modeBar, extraPresses: 2)])

        // When / Then: the printed line and the section name the test and its extra presses.
        #expect(scan.lines == ["⚠︎ re-pressed: \(modeBar) — 2 extra presses (TC-89)"])
        #expect(scan.markdownLines == [
            "**Re-pressed segments (1)** — a segment press that did not commit, repeated inside one attempt (TC-89)",
            "",
            "- \(modeBar) — 2 extra presses",
            ""
        ])
    }

    @Test("One extra press is singular")
    func singularPress() {
        // Given / When / Then: a single re-press reads "1 extra press".
        #expect(RePressedTest(test: "T.C m", extraPresses: 1).line == "⚠︎ re-pressed: T.C m — 1 extra press (TC-89)")
    }

    @Test("A clean UI lane prints nothing and states none in the summary")
    func cleanUILane() {
        // Given / When: a complete scan with no re-press.
        let scan = RePressScan(uiTestCount: 12, scannedCount: 12, rePressed: [])

        // Then: silence in the log, a one-line "none" in the summary.
        #expect(scan.lines.isEmpty)
        #expect(scan.markdownLines == ["Re-pressed segments: none (12 UI tests read, TC-89).", ""])
    }

    @Test("A scan cut short by its budget says so in the log and the summary")
    func incompleteScan() {
        // Given / When: 5 of 40 UI tests read.
        let scan = RePressScan(uiTestCount: 40, scannedCount: 5, rePressed: [])

        // Then: the shortfall is stated rather than read as "none".
        let note = "⚠︎ re-press scan incomplete: 5 of 40 UI tests read before the time budget ran out"
        #expect(scan.lines == [note])
        #expect(scan.markdownLines.contains("_\(note)._"))
    }

    @Test("A lane with no UI test renders nothing")
    func noUITests() {
        // Given / When / Then: a unit lane's scan adds no line and no section.
        #expect(RePressScan.none.lines.isEmpty)
        #expect(RePressScan.none.markdownLines.isEmpty)
    }
}
