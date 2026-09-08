//
//  InactivityWatchdogStateTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("InactivityWatchdogState")
struct InactivityWatchdogStateTests {
    /// The run's origin, so every case reads as an offset from a fixed clock rather than from `now`.
    private let start = Date(timeIntervalSince1970: 1_757_337_600)

    private func makeState(building: TimeInterval = 180,
                           testing: TimeInterval = 300,
                           wall: TimeInterval? = nil) -> InactivityWatchdogState {
        InactivityWatchdogState(
            plan: InactivityWatchdogPlan(buildingTimeout: building, testingTimeout: testing, wallTimeout: wall),
            startedAt: start
        )
    }

    @Test("a run that has said nothing yet is still bounded, from its start")
    func silenceIsMeasuredFromTheRunStart() {
        // Given: a run that produced no output at all.
        let state = makeState()

        // When: the build threshold elapses.
        let verdict = state.verdict(now: start.addingTimeInterval(180))

        // Then: it trips — an xcodebuild that never prints is the worst hang, not an exempt one.
        #expect(verdict == .silent(phase: .building, seconds: 180, lastLine: "(no output)"))
    }

    @Test("output resets the clock")
    func outputResetsTheClock() {
        // Given: a run that is compiling.
        var state = makeState()

        // When: it prints at t+500 and we look 170 s after that (t+670, but only 170 s of silence).
        state.observe("[57/110] Compiling Bagbutik_Core HTTPMethod.swift\n", at: start.addingTimeInterval(500))

        // Then: the build threshold has not been reached — elapsed run time is not silence.
        #expect(state.verdict(now: start.addingTimeInterval(670)) == .running)
        #expect(state.phase == .building)
    }

    @Test("a long step whose worst slow-VM gap is 55 s cannot trip the build threshold")
    func slowVMCompileDoesNotTrip() {
        // Given: the 266 s step measured on 2026-09-08's slow Codemagic VM (TC-69), printing at the
        // worst healthy gap observed anywhere that day (22 s) scaled to that VM's ≈2.5× — 55 s.
        var state = makeState()
        for step in stride(from: 0.0, through: 265.0, by: 55.0) {
            state.observe("[57/110] Compiling Bagbutik_Core HTTPMethod.swift\n",
                          at: start.addingTimeInterval(step))
        }

        // When/Then: still running at the end of the step — the arm bounds the GAPS (180 s is ~3× the
        // 55 s worst), not the 266 s the step took, which is why 600 s was the wrong size for it.
        #expect(state.verdict(now: start.addingTimeInterval(266)) == .running)
    }

    @Test("the launch report ends the build phase, so the testing threshold bounds the 2026-09-08 hang")
    func launchReportSwitchesToTheTightThreshold() {
        // Given: the incident's real last line, at the real offset (13:05:39 in a step that began
        // ≈13:00:40) — after which xcodebuild printed nothing for 22 min 27 s.
        var state = makeState()
        let lastLine = "2026-09-08 13:05:39.495 xcodebuild[6019:28326] [MT] IDELaunchReport:"
            + " ef56db0547124800: com.apple.dt.IDERunOperationWorkerFinished {"
        state.observe(lastLine + "\n", at: start.addingTimeInterval(299))

        // When: 300 s of silence follow.
        let verdict = state.verdict(now: start.addingTimeInterval(599))

        // Then: it is the TESTING threshold that fires — 5 min, the arm pinned to xcodebuild's own
        // per-test allowance, and nothing like the 22:27 the run actually cost.
        #expect(state.phase == .testing)
        guard case let .silent(phase, seconds, quoted) = verdict else {
            Issue.record("expected a silent verdict, got \(verdict)")
            return
        }
        #expect(phase == .testing)
        #expect(seconds == 300)
        #expect(quoted.hasPrefix("2026-09-08 13:05:39.495 xcodebuild[6019:28326] [MT] IDELaunchReport:"))
    }

    @Test("the phase never goes back to building once testing has started")
    func phaseIsOneWay() {
        // Given: a run that has started testing.
        var state = makeState()
        state.observe("Testing started\n", at: start.addingTimeInterval(10))

        // When: a build-shaped line arrives afterwards (xcodebuild interleaves them under parallelism).
        state.observe("[57/110] Compiling Bagbutik_Core HTTPMethod.swift\n", at: start.addingTimeInterval(20))

        // Then: the tight threshold stays armed.
        #expect(state.phase == .testing)
    }

    @Test("the wall cap is reported ahead of a simultaneous silence")
    func wallCapWins() {
        // Given: a run with an opt-in wall cap that is also silent.
        var state = makeState(wall: 400)
        state.observe("Testing started\n", at: start)

        // When: both limits have been passed at t+400.
        let verdict = state.verdict(now: start.addingTimeInterval(400))

        // Then: the blunter reason is the one reported.
        #expect(verdict == .wallExceeded(seconds: 400))
    }

    @Test("a disabled arm never trips even when the other one would")
    func disabledArmNeverTrips() {
        // Given: the build arm off, the testing arm armed, and a run still compiling.
        var state = makeState(building: 0)
        state.observe("[57/110] Compiling Bagbutik_Core HTTPMethod.swift\n", at: start)

        // When/Then: an hour of compile silence is tolerated.
        #expect(state.verdict(now: start.addingTimeInterval(3600)) == .running)
    }

    @Test("blank output counts as liveness but never becomes the quoted line")
    func blankOutputKeepsTheInformativeLine() {
        // Given: a real line, then the blank lines xcodebuild pads its reports with.
        var state = makeState()
        state.observe("Touch /ci-home/ExampleApp.app\n", at: start.addingTimeInterval(10))
        state.observe("\n\n", at: start.addingTimeInterval(500))

        // When/Then: the clock reset (no verdict at t+600, only 100 s of silence) but the quote stands.
        #expect(state.verdict(now: start.addingTimeInterval(600)) == .running)
        #expect(state.lastLine == "Touch /ci-home/ExampleApp.app")
    }

    @Test("a long xcodebuild line is collapsed and elided so the failure line stays readable")
    func longLinesAreCondensed() {
        // Given: a `SwiftCompile` line of the shape that runs to hundreds of columns.
        var state = makeState()
        let long = "SwiftCompile normal arm64 Compiling\t" + String(repeating: "MainView.swift ", count: 40)
        state.observe(long + "\n", at: start)

        // Then: whitespace is collapsed, the length is capped, and the elision is visible.
        #expect(state.lastLine.count == InactivityWatchdogState.lastLineLimit + 1)
        #expect(state.lastLine.hasSuffix("…"))
        #expect(!state.lastLine.contains("\t"))
    }

    @Test("the failure line names the cause as a host failure, with the seconds and the last line")
    func failureLineWording() {
        // Given: the incident's verdict.
        let verdict = InactivityWatchdogState.Verdict.silent(phase: .testing,
                                                             seconds: 300,
                                                             lastLine: "IDERunOperationWorkerFinished {")
        // When/Then: one unmistakable line that classifies the red without opening the .xcresult.
        #expect(verdict.failureLine == "❌ xcodebuild silent for 300 s after"
            + " \"IDERunOperationWorkerFinished {\" — killed; host failure, not a test failure")
        #expect(verdict.isFatal)
        #expect(InactivityWatchdogState.Verdict.running.failureLine == nil)
        #expect(!InactivityWatchdogState.Verdict.running.isFatal)
    }

    @Test("the wall-cap failure line names the knob that produced it")
    func wallFailureLineNamesTheKnob() {
        // Given/When/Then: a lane that opted into a wall cap must be able to tell which limit fired.
        let line = InactivityWatchdogState.Verdict.wallExceeded(seconds: 1200).failureLine
        #expect(line == "❌ xcodebuild exceeded the TEST_WALL_TIMEOUT wall cap after 1200 s"
            + " — killed; host failure, not a test failure")
    }
}
