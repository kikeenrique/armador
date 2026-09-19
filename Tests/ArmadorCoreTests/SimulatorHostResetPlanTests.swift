//
//  SimulatorHostResetPlanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("SimulatorHostResetPlan")
struct SimulatorHostResetPlanTests {
    @Test("the sequence is devices → both GUIs → service, in that order")
    func order() {
        // Given/When: the plan as `armador sim-restart-core` runs it.
        let steps = SimulatorHostResetPlan().steps
        // Then: devices go down first, the two host GUIs next, the service last.
        #expect(steps.count == 4)
        #expect(steps[0].executable == "xcrun")
        #expect(steps[0].arguments == ["simctl", "shutdown", "all"])
        #expect(steps[1].executable == "killall")
        #expect(steps[1].arguments == ["Simulator"])
        #expect(steps[2].executable == "killall")
        #expect(steps[2].arguments == ["DeviceHub"])
        #expect(steps[3].executable == "killall")
        #expect(steps[3].arguments == ["com.apple.CoreSimulator.CoreSimulatorService"])
    }

    @Test("both simulator host GUIs a human may have open are quit — Xcode 27 ships Device Hub, not Simulator.app")
    func bothHostGUIs() {
        // Given: the plan runs on hosts pinned to either Xcode generation; armador opens neither GUI
        // itself, but a developer's own one still holds the render server.
        let killall = SimulatorHostResetPlan().steps.filter { $0.executable == "killall" }
        let quit = killall.flatMap(\.arguments)
        // Then: the process name of each generation's GUI is signalled.
        #expect(quit.contains("Simulator"))
        #expect(quit.contains("DeviceHub"))
    }

    @Test("every step tolerates failure — nothing running is the success case (idempotence)")
    func tolerance() {
        let allTolerated = SimulatorHostResetPlan().steps.allSatisfy(\.tolerateFailure)
        #expect(allTolerated)
    }

    @Test("the service is stopped GRACEFULLY — an abrupt -9 flaked the next runner launch (TC-34)")
    func gracefulSignals() {
        let signals = SimulatorHostResetPlan().steps.flatMap(\.arguments)
        #expect(!signals.contains("-9"))
        #expect(!signals.contains("-KILL"))
    }

    @Test("the settle pause is configurable and defaults to a short wait")
    func settle() {
        #expect(SimulatorHostResetPlan().settleSeconds == 3)
        #expect(SimulatorHostResetPlan(settleSeconds: 0).settleSeconds == 0)
    }

    @Test("every step says why it exists, so a CI log explains itself")
    func purposes() {
        let allExplained = SimulatorHostResetPlan().steps.allSatisfy { !$0.purpose.isEmpty }
        #expect(allExplained)
    }
}
