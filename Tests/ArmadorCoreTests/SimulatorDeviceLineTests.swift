//
//  SimulatorDeviceLineTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

/// TC-80: the device-line parse the exact-name match rests on.
@Suite("SimulatorList — device-line parse")
struct SimulatorDeviceLineTests {
    @Test("a worktree-suffixed, unavailable line parses into name, UDID, state and note")
    func fullLine() {
        // Given / When: one unfiltered device line with trailing whitespace, as simctl prints it.
        let device = SimulatorList.device(
            fromLine: "    iPhone 17 Pro (wt) (AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE) (Shutdown) (unavailable, gone) ",
            runtime: "iOS 26.5"
        )

        // Then: the name keeps its own parentheses and the trailing group becomes the note.
        #expect(device == SimulatorDevice(name: "iPhone 17 Pro (wt)",
                                          udid: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE",
                                          state: "Shutdown",
                                          runtime: "iOS 26.5",
                                          availabilityNote: "unavailable, gone"))
    }

    @Test("headers and blank lines are not devices")
    func nonDeviceLines() {
        // Given / When / Then: non-device lines parse to nil.
        #expect(SimulatorList.device(fromLine: "-- iOS 26.5 --", runtime: "iOS 26.5") == nil)
        #expect(SimulatorList.device(fromLine: "== Devices ==", runtime: "iOS 26.5") == nil)
        #expect(SimulatorList.device(fromLine: "", runtime: "iOS 26.5") == nil)
    }
}
