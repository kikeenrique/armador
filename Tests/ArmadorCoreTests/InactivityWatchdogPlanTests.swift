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
    @Test("no options at all arms both inactivity thresholds and leaves the wall cap off")
    func defaults() {
        // Given: an invocation that passed none of the four watchdog options — the default CI and
        // local shape, and the ONLY shape after the `TEST_*` variables were retired (2026-09-10).
        // When: the plan resolves from those options.
        let plan = InactivityWatchdogPlan.resolved()

        // Then: the documented defaults apply, nothing bounds total wall clock, and the line says the
        // numbers are the constants rather than this lane's.
        #expect(plan.buildingTimeout == 180)
        #expect(plan.testingTimeout == 300)
        #expect(plan.wallTimeout == nil)
        #expect(plan.isEnabled)
        #expect(plan.collectorTimeout == 660)
        #expect(plan.defersToCollector)
        #expect(plan.overrides.isEmpty)
        #expect(plan.summary == "build 180 s · testing 300 s · wall off · collector 660 s (defaults)")
    }

    @Test("the build arm stays sized against COMPILE silence — the handoff stall is fixed structurally")
    func buildArmSizing() {
        // Given/When/Then: 180 s is ~3× the worst healthy gap between two xcodebuild lines inside a
        // compile phase (22 s measured, ≈55 s scaled to the slow 3-core VM). A raise to 600 s was
        // proposed on 2026-09-15 against the build→test handoff measurements and WITHDRAWN the same
        // day: that stall is a fresh simulator clone failing to become ready under host load (the
        // killed clone never reached install; the same path takes 3 s idle), and the remedy is
        // `WorkerCap.runsDirectOnDevice(workers:)` — a serial lane creates no clone. A number sized for
        // the pathological case would have bought a ten-minute hang on every genuinely dead host.
        #expect(InactivityWatchdogPlan.defaultBuildingTimeout == 180)
        #expect(InactivityWatchdogPlan.defaultBuildingTimeout < InactivityWatchdogPlan.defaultTestingTimeout)
    }

    @Test("the streaming lanes' first test line leaves the build phase", arguments: [
        "◇ Test run started.",
        "Running tests...",
        "Test Suite 'All tests' started at 2026-09-15 10:02:11.483",
        "Test Case '-[ApplicationUITests.RotateFlowTests testRotate]' started."
    ])
    func streamingLanesLeaveTheBuildPhase(line: String) {
        // Given: a line a lane prints only when it runs with NO simulator clone — native macOS
        // in-process, `--no-parallel`, or (since TC-74) a cap that resolved to one worker.
        // When/Then: it switches the run to the tight testing arm at its FIRST test rather than
        // leaving the whole session under the build arm, which is the point of running direct.
        #expect(InactivityWatchdogPlan.leavesBuildPhase(line))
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
        // Given/When: only `--inactivity-collector-timeout 0` is passed.
        let plan = InactivityWatchdogPlan.resolved(collectorTimeout: 0)

        // Then: the pre-TC-72 behaviour is back and the summary says so, arms untouched — and it names
        // the option that moved it, so the log distinguishes "off by choice" from "off by default".
        #expect(!plan.defersToCollector)
        #expect(plan.timeout(for: .testing) == 300)
        #expect(plan.summary
            == "build 180 s · testing 300 s · wall off · collector off (set by --inactivity-collector-timeout)")
    }

    @Test("--inactivity-timeout 0 disables the whole watchdog, wall cap included")
    func ingZeroDisablesEverything() {
        // Given/When: the one documented off switch, with the other options still set.
        let plan = InactivityWatchdogPlan.resolved(testingTimeout: 0,
                                                   buildingTimeout: 900,
                                                   wallTimeout: 1200)

        // Then: nothing is armed — one option turns the feature off, as the help text promises.
        #expect(!plan.isEnabled)
        #expect(plan.timeout(for: .building) == nil)
        #expect(plan.timeout(for: .testing) == nil)
        #expect(plan.wallTimeout == nil)
        #expect(!plan.defersToCollector)
        #expect(plan.summary == "disabled (--inactivity-timeout 0)")
    }

    @Test("the build arm can be disabled on its own, leaving the testing arm armed")
    func buildArmDisabledAlone() {
        // Given/When: only the build-phase threshold is zeroed.
        let plan = InactivityWatchdogPlan.resolved(buildingTimeout: 0)

        // Then: silence while compiling is tolerated forever, silence once testing started is not.
        #expect(plan.isEnabled)
        #expect(plan.timeout(for: .building) == nil)
        #expect(plan.timeout(for: .testing) == 300)
        #expect(plan.summary
            == "build off · testing 300 s · wall off · collector 660 s (set by --inactivity-build-timeout)")
    }

    @Test("explicit overrides are honoured and rendered in the pre-run line")
    func overrides() {
        // Given/When: a lane tightening every option, the shape the local reproduction uses.
        let plan = InactivityWatchdogPlan.resolved(testingTimeout: 1,
                                                   buildingTimeout: 2,
                                                   wallTimeout: 45,
                                                   collectorTimeout: 30)

        // Then: the numbers are the caller's, and the summary names all four options as the source.
        #expect(plan.timeout(for: .building) == 2)
        #expect(plan.timeout(for: .testing) == 1)
        #expect(plan.wallTimeout == 45)
        #expect(plan.collectorTimeout == 30)
        #expect(plan.summary == "build 2 s · testing 1 s · wall 45 s · collector 30 s (set by "
            + "--inactivity-timeout --inactivity-build-timeout --wall-timeout "
            + "--inactivity-collector-timeout)")
    }

    @Test("a negative value falls back to the default rather than silently disarming", arguments: [
        -30.0, -0.5, -1
    ])
    func negativeFallsBackToDefault(raw: Double) {
        // Given/When: a negative seconds value. (An unparseable one cannot reach here any more —
        // ArgumentParser rejects it before the command runs, which is one thing the option bought
        // over the `TEST_INACTIVITY_TIMEOUT` string this replaced.)
        let plan = InactivityWatchdogPlan.resolved(testingTimeout: raw)

        // Then: the default still bounds the run — a typo must never be why a hang went unbounded.
        #expect(plan.testingTimeout == InactivityWatchdogPlan.defaultTestingTimeout)
        #expect(plan.isEnabled)
    }

    @Test("the option names are the flags, so nothing renders a retired environment variable")
    func optionNamesAreFlags() {
        // Given/When/Then: the four names the summary and the wall-cap failure line interpolate are
        // command-line options — a run's own log can never again point a reader at a `TEST_*` knob
        // that no longer exists.
        #expect(InactivityWatchdogPlan.testingTimeoutOption == "--inactivity-timeout")
        #expect(InactivityWatchdogPlan.buildingTimeoutOption == "--inactivity-build-timeout")
        #expect(InactivityWatchdogPlan.wallTimeoutOption == "--wall-timeout")
        #expect(InactivityWatchdogPlan.collectorTimeoutOption == "--inactivity-collector-timeout")
    }

    @Test("the exit code is the next free one after the 0-test tripwire's")
    func exitCodeIsDistinct() {
        // Given/When/Then: 3 is the tripwire's, 65 xcodebuild's test failure — this must be neither.
        #expect(InactivityWatchdogPlan.exitCode == 4)
    }

    @Test("real lines from the 2026-09-08 hang mark the end of the build phase", arguments: [
        "2026-09-08 13:05:39.437 xcodebuild[6019:46770]  iOSSimulator: 7FEA32C3-1111-4111-8111-111111111111:"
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
