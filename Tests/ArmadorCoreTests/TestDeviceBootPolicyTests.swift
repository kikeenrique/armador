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
    /// A plan whose targets carry `settings` as their "Execute in parallel", in order; nil leaves the key
    /// out, as a plan that keeps the editor default does.
    static func plan(_ settings: [Bool?]) throws -> TestPlanFile {
        let targets = settings.enumerated().map { index, setting in
            let parallel = setting.map { #","parallelizable":\#($0)"# } ?? ""
            return #"{"target":{"name":"ExampleTarget\#(index)Tests"}\#(parallel)}"#
        }
        return try TestPlanFile(name: "Logic",
                                json: #"{"defaultOptions":{},"testTargets":[\#(targets.joined(separator: ","))],"version":1}"#)
    }

    @Test("a direct iOS run boots its device before xcodebuild starts")
    func iOSDirectPreBoots() {
        // Given/When: an iOS run on the device itself (`--no-parallel`, or a cap of one worker).
        // Then: armador boots it, so xcodebuild finds it booted and leaves it running.
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: false, use: .direct))
    }

    @Test("a direct visionOS run boots its device before xcodebuild starts")
    func visionOSDirectPreBoots() {
        // Given/When: a visionOS run on the device itself — the UI lanes' `--no-parallel` shape.
        // Then: the same pre-boot as iOS.
        #expect(TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: false, use: .direct))
    }

    @Test("a -testPlan run whose plan could not be read boots its device — the plan may run it direct")
    func planDecidedRunPreBoots() {
        // Given: `armador test ios ExampleApp-Tests -testPlan Logic` with no `--max-workers`, which asks
        // xcodebuild for no clones, and a plan armador could not read.
        let use = TestDeviceBootPolicy.use(platform: .iOS, planDecides: true, plan: nil)

        // When/Then: the plan decides, unknown to armador, and the device is booted, whether the plan
        // then runs serially on it or clones it (which a booted source does not prevent).
        #expect(use == .planDecides)
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: false, use: use))
        #expect(TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: false, use: use))
    }

    @Test("a -testPlan run whose plan tests in parallel is not booted, and its line says why")
    func parallelPlanDoesNotPreBoot() throws {
        // Given: a plan with one parallelizable target beside a serial one, and no typed parallelism.
        let plan = try Self.plan([false, true])

        // When: the run's device use is decided from the plan.
        let use = TestDeviceBootPolicy.use(platform: .iOS, planDecides: true, plan: plan)

        // Then: the run tests on clones, nothing is booted first, and the line says so.
        #expect(use == .planOnClones)
        #expect(!TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: false, use: use))
        #expect(!TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: false, use: use))
        #expect(TestDeviceBootPolicy.notBootedLine
            == "▶ device: not booted by this run (the test plan tests in parallel, on clones, so the "
            + "checkout's device is not booted first)")
    }

    @Test("a -testPlan run whose every target is serial is a direct run, booted and left running")
    func serialPlanIsDirect() throws {
        // Given: a plan whose targets all say "Execute in parallel" off, and no typed parallelism.
        let plan = try Self.plan([false, false])

        // When: the run's device use is decided from the plan.
        let use = TestDeviceBootPolicy.use(platform: .iOS, planDecides: true, plan: plan)

        // Then: the run is direct, so it is booted and its line promises the device stays running.
        #expect(use == .direct)
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: false, use: use))
        #expect(TestDeviceBootPolicy.deviceLine(.booted, use: use).contains("left running"))
    }

    @Test("a plan that leaves a target to the editor default keeps the plan-decides boot")
    func planWithDefaultSettingKeepsPlanDecides() throws {
        // Given: a plan with a serial target and one whose setting is absent.
        let plan = try Self.plan([false, nil])

        // When/Then: armador cannot tell how it runs, so the run is booted with today's wording.
        #expect(TestDeviceBootPolicy.use(platform: .iOS, planDecides: true, plan: plan) == .planDecides)
    }

    @Test("an explicit --no-parallel or --max-workers decides over the plan")
    func explicitOptionsOverPlan() throws {
        // Given: a plan that tests in parallel, under a typed parallelism choice, so the plan does not decide.
        let plan = try Self.plan([true])

        // When: the run's device use is decided.
        let use = TestDeviceBootPolicy.use(platform: .iOS, planDecides: false, plan: plan)

        // Then: the typed choice stands: `--no-parallel` (no clones asked) boots as a direct run, and a
        // typed worker cap of two or more (clones asked) leaves the boot to xcodebuild.
        #expect(use == .direct)
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: false, use: use))
        #expect(!TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: true, use: use))
    }

    @Test("a watch run is direct and booted, whatever its plan says")
    func watchIgnoresParallelPlan() throws {
        // Given: a watch run naming a plan that tests in parallel.
        let plan = try Self.plan([true])

        // When: the run's device use is decided, as if the plan decided.
        let use = TestDeviceBootPolicy.use(platform: .watchOS, planDecides: true, plan: plan)

        // Then: a clone of a watch is not paired, so the run stays direct and its devices are booted.
        #expect(use == .direct)
        #expect(TestDeviceBootPolicy.preBoots(platform: .watchOS, requestsClones: false, use: use))
    }

    @Test("an explicit clone run leaves the boot to xcodebuild, which owns its clones")
    func parallelDoesNotPreBoot() {
        // Given/When: an iOS run the invocation itself sends to 2+ clones. Then: nothing is booted by armador.
        #expect(!TestDeviceBootPolicy.preBoots(platform: .iOS, requestsClones: true, use: .direct))
        #expect(!TestDeviceBootPolicy.preBoots(platform: .visionOS, requestsClones: true, use: .direct))
    }

    @Test("native macOS has no simulator to boot, whatever its plan says")
    func macOSDoesNotPreBoot() throws {
        // Given/When: a macOS run, which never asks for clones, with and without a parallel plan.
        let use = try TestDeviceBootPolicy.use(platform: .macOS, planDecides: true, plan: Self.plan([true]))

        // Then: no boot, and no clone line either, since the run is not one on clones.
        #expect(!TestDeviceBootPolicy.preBoots(platform: .macOS, requestsClones: false, use: .direct))
        #expect(use == .direct)
    }

    @Test("a watch run always boots its devices, even when clones were asked for")
    func watchAlwaysPreBoots() {
        // Given/When: a watch run, with or without a request for clones. Then: armador boots, because a
        // watch run never uses clones.
        #expect(TestDeviceBootPolicy.preBoots(platform: .watchOS, requestsClones: false, use: .direct))
        #expect(TestDeviceBootPolicy.preBoots(platform: .watchOS, requestsClones: true, use: .direct))
    }

    @Test("only watchOS and tvOS run direct whatever the flags say, each with its own reason")
    func runsDirectOnly() {
        // Given/When: each platform. Then: only watchOS and tvOS are forced off clones.
        #expect(TestDeviceBootPolicy.runsDirectOnly(.watchOS))
        #expect(TestDeviceBootPolicy.runsDirectOnly(.tvOS))
        #expect(!TestDeviceBootPolicy.runsDirectOnly(.iOS))
        #expect(!TestDeviceBootPolicy.runsDirectOnly(.visionOS))
        #expect(!TestDeviceBootPolicy.runsDirectOnly(.macOS))
        // Then: the `▶ machine:` line of each says why.
        #expect(TestDeviceBootPolicy.directOnlyReason(.watchOS)
            == "watchOS, direct on the paired watch (a clone is not paired)")
        #expect(TestDeviceBootPolicy.directOnlyReason(.tvOS)
            == "tvOS, direct on the checkout's device (armador uses no tvOS clones)")
        #expect(TestDeviceBootPolicy.directOnlyReason(.iOS) == nil)
    }

    @Test("a tvOS run is direct on its one booted device, whatever its plan says")
    func tvIgnoresParallelPlan() throws {
        // Given: a tvOS run naming a plan that tests in parallel.
        let plan = try Self.plan([true])

        // When: the run's device use is decided, as if the plan decided.
        let use = TestDeviceBootPolicy.use(platform: .tvOS, planDecides: true, plan: plan)

        // Then: direct, booted first, clones asked for or not, and with no companion device.
        #expect(use == .direct)
        #expect(TestDeviceBootPolicy.preBoots(platform: .tvOS, requestsClones: false, use: use))
        #expect(TestDeviceBootPolicy.preBoots(platform: .tvOS, requestsClones: true, use: use))
        #expect(TestDeviceBootPolicy.bootOrder(platform: .tvOS) == [.destination])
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
