//
//  InactivityWatchdogPlanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("InactivityWatchdogPlan")
struct InactivityWatchdogPlanTests {
    @Test("an empty environment arms both inactivity thresholds and leaves the wall cap off")
    func defaults() {
        // Given: no watchdog variables set at all — the default CI and local shape.
        // When: the plan resolves from that environment.
        let plan = InactivityWatchdogPlan(environment: [:])

        // Then: the documented defaults apply and nothing bounds total wall clock.
        #expect(plan.buildingTimeout == 180)
        #expect(plan.testingTimeout == 300)
        #expect(plan.wallTimeout == nil)
        #expect(plan.isEnabled)
        #expect(plan.collectorTimeout == 660)
        #expect(plan.defersToCollector)
        #expect(plan.summary == "build 180 s · testing 300 s · wall off · collector 660 s")
    }

    @Test("the collector ceiling clears simctl diagnose's own 600 s bound")
    func collectorCeiling() {
        // Given/When/Then: 660 s = the collector's `--timeout=600` plus a minute of grace (TC-72), so
        // a collection that finishes within its own bound is never the thing that kills the lane.
        #expect(InactivityWatchdogPlan.defaultCollectorTimeout == 660)
        #expect(InactivityWatchdogPlan.defaultCollectorTimeout
            > InactivityWatchdogPlan.defaultTestingTimeout)
    }

    @Test("the collector deferral can be turned off on its own")
    func collectorDeferralDisabled() {
        // Given/When: only the collector knob is zeroed.
        let plan = InactivityWatchdogPlan(environment: ["TEST_INACTIVITY_COLLECTOR_TIMEOUT": "0"])

        // Then: the pre-TC-72 behaviour is back and the summary says so, arms untouched.
        #expect(!plan.defersToCollector)
        #expect(plan.timeout(for: .testing) == 300)
        #expect(plan.summary == "build 180 s · testing 300 s · wall off · collector off")
    }

    @Test("TEST_INACTIVITY_TIMEOUT=0 disables the whole watchdog, wall cap included")
    func ingZeroDisablesEverything() {
        // Given: the one documented off switch, with the other knobs still set.
        let environment = [
            "TEST_INACTIVITY_TIMEOUT": "0",
            "TEST_INACTIVITY_BUILD_TIMEOUT": "900",
            "TEST_WALL_TIMEOUT": "1200"
        ]

        // When: the plan resolves.
        let plan = InactivityWatchdogPlan(environment: environment)

        // Then: nothing is armed — one knob turns the feature off, as the help text promises.
        #expect(!plan.isEnabled)
        #expect(plan.timeout(for: .building) == nil)
        #expect(plan.timeout(for: .testing) == nil)
        #expect(plan.wallTimeout == nil)
        #expect(!plan.defersToCollector)
        #expect(plan.summary == "disabled (TEST_INACTIVITY_TIMEOUT=0)")
    }

    @Test("the build arm can be disabled on its own, leaving the testing arm armed")
    func buildArmDisabledAlone() {
        // Given/When: only the build-phase threshold is zeroed.
        let plan = InactivityWatchdogPlan(environment: ["TEST_INACTIVITY_BUILD_TIMEOUT": "0"])

        // Then: silence while compiling is tolerated forever, silence once testing started is not.
        #expect(plan.isEnabled)
        #expect(plan.timeout(for: .building) == nil)
        #expect(plan.timeout(for: .testing) == 300)
        #expect(plan.summary == "build off · testing 300 s · wall off · collector 660 s")
    }

    @Test("explicit overrides are honoured and rendered in the pre-run line")
    func overrides() {
        // Given: a lane tightening every knob, the shape the local reproduction uses.
        let environment = [
            "TEST_INACTIVITY_TIMEOUT": "1",
            "TEST_INACTIVITY_BUILD_TIMEOUT": "2",
            "TEST_WALL_TIMEOUT": "45",
            "TEST_INACTIVITY_COLLECTOR_TIMEOUT": "30"
        ]

        // When: the plan resolves.
        let plan = InactivityWatchdogPlan(environment: environment)

        // Then: the numbers are the caller's, and the summary says so.
        #expect(plan.timeout(for: .building) == 2)
        #expect(plan.timeout(for: .testing) == 1)
        #expect(plan.wallTimeout == 45)
        #expect(plan.collectorTimeout == 30)
        #expect(plan.summary == "build 2 s · testing 1 s · wall 45 s · collector 30 s")
    }

    @Test("a typo falls back to the default rather than silently disarming", arguments: [
        "abc", "-30", "", "12x"
    ])
    func unparseableFallsBackToDefault(raw: String) {
        // Given/When: an unparseable or negative value in the environment.
        let plan = InactivityWatchdogPlan(environment: ["TEST_INACTIVITY_TIMEOUT": raw])

        // Then: the default still bounds the run — a typo must never be why a hang went unbounded.
        #expect(plan.testingTimeout == InactivityWatchdogPlan.defaultTestingTimeout)
        #expect(plan.isEnabled)
    }

    @Test("the exit code is the next free one after the 0-test tripwire's")
    func exitCodeIsDistinct() {
        // Given/When/Then: 3 is the tripwire's, 65 xcodebuild's test failure — this must be neither.
        #expect(InactivityWatchdogPlan.exitCode == 4)
    }

    @Test("real lines from the 2026-09-08 hang mark the end of the build phase", arguments: [
        "2026-09-08 13:05:39.437 xcodebuild[6019:46770]  iOSSimulator: 7FEA32C3-0000-4000-8000-000000000000:"
            + " Failed to launch app with identifier: com.example.ExampleApp and options: {",
        "2026-09-08 13:05:39.495 xcodebuild[6019:28326] [MT] IDELaunchReport: ef56db0547124800: Finished with error:"
            + " Simulator device failed to launch com.example.ExampleApp.",
        "2026-09-08 13:05:39.495 xcodebuild[6019:28326] [MT] IDELaunchReport: ef56db0547124800:"
            + " com.apple.dt.IDERunOperationWorkerFinished {",
        "Testing started",
        "Test suite 'SearchCompleterTests' started on 'Clone 1 of Apple Vision Pro (clone) - xctest (2",
        "Test case 'ItemRepositoryTests/encodeDecodeSymmetryAndMalformedBlob()' passed",
        "2026-09-08 09:46:17.437 xcodebuild[22285:98077] [MT] IDETestOperationsObserverDebug: 126.215 elapsed"
    ])
    func ingPhaseMarkers(line: String) {
        // Given: a line captured verbatim from the incident logs (or its unit-leg sibling).
        // When/Then: each one proves xcodebuild has stopped compiling — the tight threshold applies.
        #expect(InactivityWatchdogPlan.leavesBuildPhase(line))
    }

    @Test("ordinary build output does not end the build phase", arguments: [
        "SwiftCompile normal arm64 Compiling\\ MainView.swift (in target 'ApplicationCore' from project 'ExampleApp')",
        "Touch /ci-home/…/Build/Products/Debug-xrsimulator/ExampleApp.app (in target 'Application')",
        "[57/110] Compiling Bagbutik_Core HTTPMethod.swift",
        "Linting 'WaitingView.swift' (21/25)",
        "2026-09-08 13:03:58.642 appintentsmetadataprocessor[10432:46540] Starting appintentsmetadataprocessor export"
    ])
    func buildPhaseLinesDoNotArmTheTightThreshold(line: String) {
        // Given: a line from the compile portion of the same step.
        // When/Then: ordinary compile chatter keeps the run under the build arm, which bounds the
        // GAPS between these lines (180 s) rather than the length of the step they belong to.
        #expect(!InactivityWatchdogPlan.leavesBuildPhase(line))
    }

    @Test("the marker match is case-insensitive because xcodebuild is not self-consistent")
    func markersAreCaseInsensitive() {
        // Given/When/Then: the same run writes both spellings of the suite line.
        #expect(InactivityWatchdogPlan.leavesBuildPhase("Test Suite 'DesignSystemSnapshotTests' started"))
        #expect(InactivityWatchdogPlan.leavesBuildPhase("Test suite 'DesignSystemSnapshotTests' started"))
    }
}
