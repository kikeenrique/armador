//
//  TestDeviceBootPolicyTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("TestDeviceBootPolicy")
struct TestDeviceBootPolicyTests {
    @Test("a direct iOS run boots its device before xcodebuild starts")
    func iOSDirectPreBoots() {
        // Given/When: an iOS run on the device itself (`--no-parallel`, or a cap of one worker).
        // Then: armador boots it, so xcodebuild finds it booted and leaves it running.
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: false))
    }

    @Test("a direct visionOS run boots its device before xcodebuild starts")
    func visionOSDirectPreBoots() {
        // Given/When: a visionOS run on the device itself — the UI lanes' `--no-parallel` shape.
        // Then: the same pre-boot as iOS.
        #expect(TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: false))
    }

    @Test("a -testPlan run with no typed parallelism boots its device — the plan may run it direct")
    func planDecidedRunPreBoots() {
        // Given: `armador test ios ExampleApp-Tests -testPlan UITests` with no `--max-workers`, which asks
        // xcodebuild for no clones and leaves "Execute in parallel" to the plan.
        let requestsClones = false

        // When/Then: the device is booted, whether the plan then runs serially on it (the UI plan) or
        // clones it (a parallel plan, which a booted source does not prevent).
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: requestsClones))
        #expect(TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: requestsClones))
    }

    @Test("an explicit clone run leaves the boot to xcodebuild, which owns its clones")
    func parallelDoesNotPreBoot() {
        // Given/When: an iOS run the invocation itself sends to 2+ clones. Then: nothing is booted by armador.
        #expect(!TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: true))
        #expect(!TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: true))
    }

    @Test("native macOS has no simulator to boot")
    func macOSDoesNotPreBoot() {
        // Given/When: a macOS run, which never asks for clones. Then: no boot.
        #expect(!TestDeviceBootPolicy.preBoots(platform: .macOS, requestsClones: false))
    }

    @Test("a watch run always boots its devices, even when clones were asked for")
    func watchAlwaysPreBoots() {
        // Given/When: a watch run, with or without a request for clones. Then: armador boots, because a
        // watch run never uses clones.
        #expect(TestDeviceBootPolicy.preBoots(platform: .watchOS, requestsClones: false))
        #expect(TestDeviceBootPolicy.preBoots(platform: .watchOS, requestsClones: true))
    }

    @Test("only watchOS runs direct whatever the flags say")
    func watchRunsDirectOnly() {
        // Given/When: each platform. Then: only watchOS is forced off clones (a clone is not paired).
        #expect(TestDeviceBootPolicy.runsDirectOnly(.watchOS))
        #expect(!TestDeviceBootPolicy.runsDirectOnly(.iOS))
        #expect(!TestDeviceBootPolicy.runsDirectOnly(.visionOS))
        #expect(!TestDeviceBootPolicy.runsDirectOnly(.macOS))
    }

    @Test("a watch run boots the companion phone before the watch; others boot the destination alone")
    func bootOrder() {
        // Given/When: the boot order per platform.
        // Then: the phone comes first for the watch, so the pair is up when the watch boots.
        #expect(TestDeviceBootPolicy.bootOrder(platform: .watchOS) == [.companionPhone, .destination])
        #expect(TestDeviceBootPolicy.bootOrder(platform: .iOS) == [.destination])
        #expect(TestDeviceBootPolicy.bootOrder(platform: .visionOS) == [.destination])
    }
}
