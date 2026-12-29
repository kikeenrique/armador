//
//  MacUITestPreflightRefusalTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("MacUITestPreflight — what refuses a run, and the exit status")
struct MacUITestPreflightRefusalTests {
    @Test("no verdict, an ok and a warning exit 0; one stop or two exit 75", arguments: [
        ([], 0),
        ([nil, nil], 0),
        ([.ready("ok"), nil], 0),
        ([.readyWithWarning("unknown"), nil], 0),
        ([.blocked("locked"), nil], 75),
        ([nil, .blocked("runner")], 75),
        ([.ready("ok"), .blocked("runner")], 75),
        ([.blocked("locked"), .blocked("runner")], 75)
    ] as [([MacUITestPreflightVerdict?], Int32)])
    func exitStatus(verdicts: [MacUITestPreflightVerdict?], expected: Int32) {
        // Given/When: the verdicts of the checks, a check with nothing to say giving none.
        let status = MacUITestPreflight.exitCode(for: verdicts)

        // Then: only a stop refuses the run.
        #expect(status == expected)
    }

    @Test("every stop is kept, in order, and nothing else")
    func stopsKeepOrder() {
        // Given: two checks that stop the run around one that is ready and one with no verdict.
        let verdicts: [MacUITestPreflightVerdict?] = [.blocked("locked"), nil, .ready("ok"), .blocked("runner")]

        // When: the stops are picked.
        let stops = MacUITestPreflight.stops(in: verdicts)

        // Then: both are reported, the Mac's state first.
        #expect(stops == [.blocked("locked"), .blocked("runner")])
    }

    @Test("without a run to start, only the warning's wording differs")
    func standaloneWording() {
        // Given: a ready Mac, a locked one and one whose screen lock cannot be read.
        let ready = MacUITestConditions(userName: "runner",
                                        consoleUserName: "runner",
                                        hasGUISession: true,
                                        sessionOnConsole: true,
                                        screenLocked: nil,
                                        onlineDisplays: 1,
                                        awakeDisplays: 1,
                                        mainDisplayScale: 2)
        var locked = ready
        locked.screenLocked = true
        var unread = ready
        unread.hasGUISession = false
        unread.sessionOnConsole = nil

        // When: the unread Mac's verdict is taken for a run and alone.
        let beforeRun = MacUITestPreflight.verdict(for: unread)
        let alone = MacUITestPreflight.verdict(for: unread, startsRun: false)

        // Then: each warning is true of its command, and the other two lines are the same in both.
        let start = "preflight: runner on the console; "
            + "this process has no window-server session, so the screen lock is unknown — "
        let end = ", and a \"Failed to activate application\" red means the Mac was not usable"
        #expect(beforeRun == .readyWithWarning(start + "the run goes on" + end))
        #expect(alone == .readyWithWarning(start + "a run would go on" + end))
        for conditions in [ready, locked] {
            #expect(MacUITestPreflight.verdict(for: conditions, startsRun: false) == MacUITestPreflight.verdict(for: conditions))
        }
    }
}
