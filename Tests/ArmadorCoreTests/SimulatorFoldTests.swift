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

    @Test("an inactive display still lit, as after an erase and boot, moves the hinge away and back first")
    func litInactiveDisplayGoesThroughTheOtherPose() throws {
        // Given: the posture read right after the lane's erase and boot (cover active at 0°, the inner
        // display lit too), and the same pose once a fold through `open` had left only the cover lit.
        let afterBoot = try ShowcasePosture.decode("""
        { "hingeAngle": 0,
          "activeDisplay": { "role": "cover", "active": true, "backlight": "activeOn" },
          "displays": [ { "role": "cover", "active": true, "backlight": "activeOn" },
                        { "role": "inner", "active": false, "backlight": "activeOn" } ] }
        """)
        let settled = try ShowcasePosture.decode("""
        { "hingeAngle": 0,
          "activeDisplay": { "role": "cover", "active": true, "backlight": "activeOn" },
          "displays": [ { "role": "cover", "active": true, "backlight": "activeOn" },
                        { "role": "inner", "active": false, "backlight": "off" } ] }
        """)

        // When: the sequences for each pose are asked for.
        // Then: after the boot, folded, the hinge first opens and closes (a `close` sent to the folded,
        // unsettled device is the one that failed), then opens when the inner display is asked for; a
        // settled device asked for the other pose, an older AXe without `displays` and an unread posture
        // send the pose alone.
        #expect(SimulatorFold.hingeSequence(for: .closed, before: afterBoot) == [.open, .closed])
        #expect(SimulatorFold.hingeSequence(for: .open, before: afterBoot) == [.open, .closed, .open])
        #expect(SimulatorFold.hingeSequence(for: .open, before: settled) == [.open])
        let older = try ShowcasePosture.decode(#"{ "activeDisplay": { "role": "cover" } }"#)
        #expect(SimulatorFold.hingeSequence(for: .closed, before: older) == [.closed])
        #expect(SimulatorFold.hingeSequence(for: .open, before: nil) == [.open])
        #expect(afterBoot.summary == "angle 0°, cover display active, backlight activeOn, inner display lit too")
        #expect(settled.summary == "angle 0°, cover display active, backlight activeOn")
    }

    @Test("a device already in the pose asked for, its other display unlit, is not folded")
    func alreadyInPoseSendsNothing() throws {
        // Given: a settled device folded (cover active, inner off) and one unfolded (inner active, cover
        // off), as a run leaves it for the next.
        let folded = try ShowcasePosture.decode("""
        { "hingeAngle": 0,
          "activeDisplay": { "role": "cover", "active": true, "backlight": "activeOn" },
          "displays": [ { "role": "cover", "active": true, "backlight": "activeOn" },
                        { "role": "inner", "active": false, "backlight": "off" } ] }
        """)
        let unfolded = try ShowcasePosture.decode("""
        { "hingeAngle": 180,
          "activeDisplay": { "role": "inner", "active": true, "backlight": "activeOn" },
          "displays": [ { "role": "cover", "active": false, "backlight": "off" },
                        { "role": "inner", "active": true, "backlight": "activeOn" } ] }
        """)

        // When: each is asked for the pose it is already in, and for the other.
        // Then: the pose it is in sends no step; the other pose is still the one step it was.
        #expect(SimulatorFold.hingeSequence(for: .closed, before: folded).isEmpty, "already folded")
        #expect(SimulatorFold.hingeSequence(for: .open, before: unfolded).isEmpty, "already unfolded")
        #expect(SimulatorFold.hingeSequence(for: .open, before: folded) == [.open])
        #expect(SimulatorFold.hingeSequence(for: .closed, before: unfolded) == [.closed])
    }

    @Test("a posture that cannot show the other display unlit does not skip the fold")
    func missingDataDoesNotSkip() throws {
        // Given: the asked-for display active, but no `displays` list (an older AXe), an inactive display
        // with no backlight reported, or no posture read at all.
        let noDisplays = try ShowcasePosture.decode(#"{ "activeDisplay": { "role": "cover" } }"#)
        let noBacklight = try ShowcasePosture.decode("""
        { "activeDisplay": { "role": "cover", "active": true, "backlight": "activeOn" },
          "displays": [ { "role": "cover", "active": true, "backlight": "activeOn" },
                        { "role": "inner", "active": false } ] }
        """)

        // When: the folded pose is asked for.
        // Then: each sends the pose once, as before the skip existed.
        #expect(SimulatorFold.hingeSequence(for: .closed, before: noDisplays) == [.closed])
        #expect(SimulatorFold.hingeSequence(for: .closed, before: noBacklight) == [.closed])
        #expect(SimulatorFold.hingeSequence(for: .closed, before: nil) == [.closed])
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
