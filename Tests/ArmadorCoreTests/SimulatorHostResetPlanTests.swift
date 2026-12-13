//
//  SimulatorHostResetPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("SimulatorHostResetPlan")
struct SimulatorHostResetPlanTests {
    @Test("the sequence is devices → service, in that order, and nothing else")
    func order() {
        // Given/When: the plan as `armador sim-restart-core` runs it.
        let steps = SimulatorHostResetPlan().steps
        // Then: devices go down first, the service last, with no step in between.
        #expect(steps.count == 2)
        #expect(steps[0].executable == "xcrun")
        #expect(steps[0].arguments == ["simctl", "shutdown", "all"])
        #expect(steps[1].executable == "killall")
        #expect(steps[1].arguments == ["com.apple.CoreSimulator.CoreSimulatorService"])
    }

    @Test("NO simulator host GUI is signalled — armador opens none, and a human's window is not its business")
    func noHostGUIIsKilled() {
        // Given: the plan as it runs on any host, whichever Xcode generation's GUI a developer left open.
        let killall = SimulatorHostResetPlan().steps.filter { $0.executable == "killall" }
        // When: the processes its `killall` steps signal are collected.
        let signalled = killall.flatMap(\.arguments)
        // Then: neither GUI's process name appears — Simulator.app (Xcode ≤26) nor Device Hub (Xcode 27).
        #expect(!signalled.contains("Simulator"), "the plan must not quit a human's Simulator.app")
        #expect(!signalled.contains("DeviceHub"), "the plan must not quit a human's Device Hub")
    }

    @Test("every step tolerates failure — nothing running is the success case (idempotence)")
    func tolerance() {
        // Given/When: whether every step of the plan tolerates a failure.
        let allTolerated = SimulatorHostResetPlan().steps.allSatisfy(\.tolerateFailure)
        // Then: all do, so a host with nothing running resets cleanly.
        #expect(allTolerated)
    }

    @Test("the service is stopped GRACEFULLY — an abrupt -9 makes the next runner launch flaky")
    func gracefulSignals() {
        // Given/When: every argument the plan passes.
        let signals = SimulatorHostResetPlan().steps.flatMap(\.arguments)
        // Then: no SIGKILL, so the service shuts down cleanly before the next runner launch.
        #expect(!signals.contains("-9"))
        #expect(!signals.contains("-KILL"))
    }

    @Test("the settle pause is configurable and defaults to a short wait")
    func settle() {
        // Given/When/Then: the default plan waits 3 s, and an explicit value replaces it.
        #expect(SimulatorHostResetPlan().settleSeconds == 3)
        #expect(SimulatorHostResetPlan(settleSeconds: 0).settleSeconds == 0)
    }

    @Test("every step says why it exists, so a CI log explains itself")
    func purposes() {
        // Given/When: whether every step carries a purpose.
        let allExplained = SimulatorHostResetPlan().steps.allSatisfy { !$0.purpose.isEmpty }
        // Then: all do.
        #expect(allExplained)
    }
}
