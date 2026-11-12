//
//  SimulatorFoldTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

/// The iPhone Duo's fold, as `armador test --device duo-cover|duo-inner` and the showcase set it: the
/// two poses and the AXe verbs they run, the pose line the banner prints, and the error a fold that did
/// not take reports.
@Suite("SimulatorFold — the poses, the pose line, a fold that did not take")
struct SimulatorFoldTests {
    @Test("the two poses map to `axe hinge close|open`, and AXe's verb is not a pose")
    func theTwoPoses() {
        // Given/When: the poses, parsed from their raw values.
        let closed = ShowcaseHingePose(rawValue: "closed")
        let open = ShowcaseHingePose(rawValue: "open")

        // Then: both parse, map to AXe's subcommands and to the display each leaves active.
        #expect(closed == .closed && open == .open)
        #expect(closed?.axeSubcommand == "close" && open?.axeSubcommand == "open")
        #expect(closed?.activeDisplayRole == "cover" && open?.activeDisplayRole == "inner")
        #expect(ShowcaseHingePose(rawValue: "close") == nil, "a pose, not AXe's verb")
        #expect(ShowcaseHingePose.allCases.map(\.rawValue) == ["closed", "open"])
    }

    @Test("the pose line names the pose, the active display and the angle AXe reported")
    func poseLine() throws {
        // Given: AXe's posture after a close, with and without an angle.
        let closed = try ShowcasePosture.decode(#"{ "activeDisplay": { "role": "cover" }, "hingeAngle": 0.2 }"#)
        let noAngle = try ShowcasePosture.decode(#"{ "activeDisplay": { "role": "inner" } }"#)

        // When/Then: the line rounds the angle and leaves it out when there is none.
        #expect(SimulatorFold.summary(of: .closed, posture: closed) == "closed, cover display active at 0°")
        #expect(SimulatorFold.summary(of: .open, posture: noAngle) == "open, inner display active")
    }

    @Test("the pre-fold log line names the angle, the active display and its backlight")
    func postureSummary() throws {
        // Given: the posture observed after the failing unfold, and an older AXe's with neither field.
        let unlit = try ShowcasePosture.decode("""
        { "activeDisplay": { "role": "cover", "backlight": "off" }, "hingeAngle": 180 }
        """)
        let older = try ShowcasePosture.decode(#"{ "activeDisplay": { "role": "inner" } }"#)

        // When/Then: the line reads each field, and says when one was not reported.
        #expect(unlit.summary == "angle 180°, cover display active, backlight off")
        #expect(older.summary == "angle unreported, inner display active, backlight unreported")
    }

    @Test("a failed hinge names the verb and the posture before, and leaves the reset to the owner")
    func hingeFailedMessage() {
        // Given/When: the error for an `axe hinge close` whose wait ran out.
        let error = SimulatorFoldError.hingeFailed(subcommand: "close",
                                                   before: "angle 0°, cover display active, backlight activeOn")

        // Then: the message carries both and no automatic reset.
        #expect(error.description.contains("`axe hinge close` failed"))
        #expect(error.description.contains("backlight activeOn"))
        #expect(error.description.contains("the owner shuts the simulator down"))
    }

    @Test("a fold that did not take names the verb, the display that is active and the one expected")
    func foldErrorMessage() {
        // Given/When: the error for an `axe hinge close` that left the inner display active.
        let error = SimulatorFoldError.didNotTake(subcommand: "close", activeRole: "inner", expectedRole: "cover")

        // Then: the message carries all three.
        #expect(error.description.contains("`axe hinge close`"))
        #expect(error.description.contains("'inner', not 'cover'"))
    }
}
