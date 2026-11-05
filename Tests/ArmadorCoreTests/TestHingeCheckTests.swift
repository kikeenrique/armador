//
//  TestHingeCheckTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import ReleaseCore
import Testing

/// `armador test --hinge`: the values the option parses, when it is refused before anything is built,
/// and the pose line the banner and the showcase README print.
@Suite("armador test --hinge — parsing, refusals, the pose line")
struct TestHingeCheckTests {
    private let duoEnvironment = [
        "SIM_DEVICE_TYPE_IOS": "iPhone Duo",
        "SIM_DEVICE_TYPE_DUO": "iPhone Duo"
    ]

    @Test("--hinge parses closed and open, the axe subcommands they run, and nothing else")
    func parsesTheTwoPoses() {
        // Given/When: the option's spellings, parsed through the raw value ArgumentParser reads.
        let closed = ShowcaseHingePose(rawValue: "closed")
        let open = ShowcaseHingePose(rawValue: "open")

        // Then: the two poses parse, map to `axe hinge close|open`, and AXe's own verb is not an alias.
        #expect(closed == .closed && open == .open)
        #expect(closed?.axeSubcommand == "close" && open?.axeSubcommand == "open")
        #expect(ShowcaseHingePose(rawValue: "close") == nil, "the option takes the pose, not AXe's verb")
        #expect(ShowcaseHingePose.allCases.map(\.rawValue) == ["closed", "open"])
    }

    @Test("a foldable iOS run is allowed in either pose", arguments: ShowcaseHingePose.allCases)
    func foldableIOSRunIsAllowed(pose: ShowcaseHingePose) {
        // Given: SIM_DEVICE_TYPE_IOS prefixed to the SIM_DEVICE_TYPE_DUO model.
        // When: the check runs for iOS.
        let refusal = TestHingeCheck.refusal(pose: pose, platform: .iOS, environment: duoEnvironment)

        // Then: nothing refuses it.
        #expect(refusal == nil, "unexpected refusal: \(refusal ?? "")")
    }

    @Test("--hinge is refused on every platform but iOS", arguments: [Platform.macOS, .visionOS])
    func refusedOffIOS(platform: Platform) throws {
        // Given/When: a Duo environment, but a macOS or visionOS run.
        let refusal = try #require(TestHingeCheck.refusal(pose: .closed, platform: platform, environment: duoEnvironment))

        // Then: the refusal names the platform.
        #expect(refusal.contains(platform.rawValue) && refusal.contains("iOS foldable"), "got: \(refusal)")
    }

    @Test("--hinge is refused on a model that is not the foldable, naming the prefix that fixes it")
    func refusedOnTheCanonicalIPhone() throws {
        // Given: the canonical iPhone as the run's model.
        var environment = duoEnvironment
        environment["SIM_DEVICE_TYPE_IOS"] = "iPhone 18 Pro"

        // When: the check runs.
        let refusal = try #require(TestHingeCheck.refusal(pose: .open, platform: .iOS, environment: environment))

        // Then: it names the model it got and the prefix that points the run at the foldable.
        #expect(refusal.contains("'iPhone 18 Pro'"), "got: \(refusal)")
        #expect(refusal.contains("SIM_DEVICE_TYPE_IOS='iPhone Duo'"), "got: \(refusal)")
    }

    @Test("--hinge is refused outside mise run, where the [env] pair is missing",
          arguments: ["SIM_DEVICE_TYPE_IOS", "SIM_DEVICE_TYPE_DUO"])
    func refusedWithoutTheEnvironmentPair(missing variable: String) throws {
        // Given: one of the two model variables absent.
        var environment = duoEnvironment
        environment[variable] = nil

        // When: the check runs.
        let refusal = try #require(TestHingeCheck.refusal(pose: .closed, platform: .iOS, environment: environment))

        // Then: it names both variables and the mise entry point.
        #expect(refusal.contains("SIM_DEVICE_TYPE_DUO") && refusal.contains("mise run test"), "got: \(refusal)")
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

    @Test("a fold that did not take names the verb, the display that is active and the one expected")
    func foldErrorMessage() {
        // Given/When: the error for an `axe hinge close` that left the inner display active.
        let error = SimulatorFoldError.didNotTake(subcommand: "close", activeRole: "inner", expectedRole: "cover")

        // Then: the message carries all three.
        #expect(error.description.contains("`axe hinge close`"))
        #expect(error.description.contains("'inner', not 'cover'"))
    }
}
