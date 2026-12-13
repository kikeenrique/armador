//
//  LogStallAlertTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("LogStallAlert — what a stalled test run says")
struct LogStallAlertTests {
    private func alert(lastLine: String? = "Testing started") -> LogStallAlert {
        LogStallAlert(label: "UITests-iOS",
                      logPath: "build/xcodebuild-UITests-iOS.log",
                      silence: .seconds(10 * 60 + 25),
                      lastLine: lastLine)
    }

    @Test("The console line and the annotation say how long, which log, the last line, and that nothing is killed")
    func consoleAndAnnotation() {
        // Given: the stall.
        let alert = alert(lastLine: "50% done: step, next")

        // When / Then: the console line reads plainly.
        #expect(alert.consoleLine == "⚠︎ stall: UITests-iOS — no new line in build/xcodebuild-UITests-iOS.log for 10 min; "
            + "nothing is killed, the run continues. Last line: «50% done: step, next»")
        // And: the annotation is a workflow command whose title and message are escaped as GitHub reads them.
        #expect(alert.annotation == "::warning title=armador test stalled%3A UITests-iOS::No new line in "
            + "build/xcodebuild-UITests-iOS.log for 10 min; nothing is killed, the run continues. "
            + "Last line: «50%25 done: step, next»")
    }

    @Test("A run that wrote no line yet says so")
    func noLastLine() {
        // Given: a stall before the run wrote anything.
        let alert = alert(lastLine: nil)

        // When / Then: the console line names the empty case.
        #expect(alert.consoleLine.hasSuffix("Last line: none yet"))
    }

    @Test("The recovery line names the run and the silence it ended")
    func resumedLine() {
        // Given / When / Then: a 14-minute silence on an unlabelled run.
        #expect(LogStallAlert.resumedLine(label: "", silence: .seconds(14 * 60 + 59))
            == "▶ stall: the unlabelled run — the log resumed after 14 min of silence")
    }
}
