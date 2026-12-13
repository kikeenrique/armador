//
//  SimulatorEnsurePlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The decision behind `SimulatorEnsure`, fed with PARSED `simctl list devices` output so the
/// parse and the decision are exercised together.
@Suite("SimulatorEnsurePlan — use, re-check, create, or fail loudly")
struct SimulatorEnsurePlanTests {
    private let name = "iPhone 17 Pro (exampleapp-1-first)"

    private func devices(_ output: String) -> [SimulatorDevice] {
        SimulatorList.devices(heading: "iOS", osVersion: "26.5", inListOutput: output)
    }

    @Test("the exact name is chosen over `Clone 1 of <name>` and `<name> (clone)`")
    func exactOverClones() throws {
        // Given: the filtered list carries both clone shapes BEFORE the real device.
        let available = devices("""
        == Devices ==
        -- iOS 26.5 --
            Clone 1 of iPhone 17 Pro (exampleapp-1-first) (11111111-1111-1111-1111-111111111111) (Booted)
            iPhone 17 Pro (exampleapp-1-first) (clone) (22222222-2222-2222-2222-222222222222) (Shutdown)
            iPhone 17 Pro (exampleapp-1-first) (33333333-3333-3333-3333-333333333333) (Shutdown)
        """)

        // When: the plan decides on the first pass.
        let decision = try SimulatorEnsurePlan.decide(device: name, availableDevices: available)

        // Then: the exact-named device is used; neither clone counts as the device or as a duplicate.
        #expect(decision == .use(udid: "33333333-3333-3333-3333-333333333333"))
    }

    @Test("a miss in the available list asks for an unfiltered re-check, never a create")
    func missRechecks() throws {
        // Given: the filtered list does not carry the device.
        let available = devices("""
        -- iOS 26.5 --
            iPhone Air (99999999-8888-7777-6666-555555555555) (Shutdown)
        """)

        // When: the plan decides on the first pass.
        let decision = try SimulatorEnsurePlan.decide(device: name, availableDevices: available)

        // Then: it asks to re-list without the filter rather than concluding "missing".
        #expect(decision == .recheckUnfiltered)
    }

    @Test("an existing but unavailable device is NOT created again — the error names what was found")
    func unavailableButExisting() throws {
        // Given: the unfiltered re-check carries the device, marked unavailable.
        let all = devices("""
        -- iOS 26.5 --
            iPhone 17 Pro (exampleapp-1-first) (44444444-4444-4444-4444-444444444444) (Shutdown) (unavailable, no runtime)
        """)

        // When: the plan decides after the re-check.
        let error = #expect(throws: SimulatorEnsureError.self) {
            try SimulatorEnsurePlan.decideAfterRecheck(device: name, allDevices: all)
        }

        // Then: it refuses to create, reporting the device's name, UDID, state, runtime and a next step.
        let found = SimulatorDevice(name: name,
                                    udid: "44444444-4444-4444-4444-444444444444",
                                    state: "Shutdown",
                                    runtime: "iOS 26.5",
                                    availabilityNote: "unavailable, no runtime")
        #expect(error == .presentButUnavailable(found))
        let message = try #require(error).description
        #expect(message.contains("'\(name)'"), "the message names the device")
        #expect(message.contains("44444444-4444-4444-4444-444444444444"), "the message carries the UDID")
        #expect(message.contains("Shutdown") && message.contains("iOS 26.5"), "state and runtime are stated")
        #expect(message.contains("xcrun simctl delete"), "a concrete next step is given")
    }

    @Test("a device missing from the unfiltered list too is created")
    func genuinelyMissing() throws {
        // Given: the unfiltered list carries only a clone and another worktree's device.
        let all = devices("""
        -- iOS 26.5 --
            Clone 1 of iPhone 17 Pro (exampleapp-1-first) (11111111-1111-1111-1111-111111111111) (Shutdown)
            iPhone 17 Pro (exampleapp-2-second) (55555555-5555-5555-5555-555555555555) (Shutdown)
        """)

        // When: the plan decides after the re-check.
        let decision = try SimulatorEnsurePlan.decideAfterRecheck(device: name, allDevices: all)

        // Then: the create path runs.
        #expect(decision == .create)
    }

    @Test("two devices with the same name are an error naming both")
    func duplicateName() throws {
        // Given: the available list carries the name twice.
        let available = devices("""
        -- iOS 26.5 --
            iPhone 17 Pro (exampleapp-1-first) (66666666-6666-6666-6666-666666666666) (Booted)
            iPhone 17 Pro (exampleapp-1-first) (77777777-7777-7777-7777-777777777777) (Shutdown)
        """)

        // When: the plan decides on the first pass.
        let error = #expect(throws: SimulatorEnsureError.self) {
            try SimulatorEnsurePlan.decide(device: name, availableDevices: available)
        }

        // Then: the error lists both devices, UDID and state each.
        #expect(error == .duplicateName(name: name, devices: available))
        let message = try #require(error).description
        #expect(message.contains("66666666-6666-6666-6666-666666666666") && message.contains("Booted"))
        #expect(message.contains("77777777-7777-7777-7777-777777777777") && message.contains("Shutdown"))
    }

    @Test("a duplicate that only shows unfiltered is an error naming both, not a create")
    func duplicateOnlyUnfiltered() {
        // Given: two same-named devices, neither available.
        let all = devices("""
        -- iOS 26.5 --
            iPhone 17 Pro (exampleapp-1-first) (66666666-6666-6666-6666-666666666666) (Shutdown) (unavailable, x)
            iPhone 17 Pro (exampleapp-1-first) (77777777-7777-7777-7777-777777777777) (Shutdown) (unavailable, y)
        """)

        // When: the plan decides after the re-check.
        let error = #expect(throws: SimulatorEnsureError.self) {
            try SimulatorEnsurePlan.decideAfterRecheck(device: name, allDevices: all)
        }

        // Then: both are named.
        #expect(error == .duplicateName(name: name, devices: all))
    }
}
