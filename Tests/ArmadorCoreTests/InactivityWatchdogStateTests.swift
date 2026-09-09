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
    /// The `simctl diagnose` xcodebuild spawned over its four clones on 2026-09-08, verbatim from
    /// `processes.txt` line 962 (pid 66819, parent 65263 = xcodebuild), with the UDIDs shortened.
    private static let diagnoseCommand = "/Library/Developer/PrivateFrameworks/CoreSimulator.framework/"
        + "Versions/A/XCTestDevices/bin/simctl diagnose -l -b --timeout=600 --log-option=--last "
        + "--log-option=4m --output=/repo/build/TestResults-UITests.xcresult/Staging/1_Test/Diagnostics/"
        + "simctl_diagnostics --no-archive --udid=BF8A0E20 --udid=E79D161A --udid=0CB4CE07"

    /// The run's origin, so every case reads as an offset from a fixed clock rather than from `now`.
    private let start = Date(timeIntervalSince1970: 1_757_337_600)

    private func makeState(building: TimeInterval = 180,
                           testing: TimeInterval = 300,
                           wall: TimeInterval? = nil,
                           collector: TimeInterval = 660) -> InactivityWatchdogState {
        InactivityWatchdogState(
            plan: InactivityWatchdogPlan(buildingTimeout: building,
                                         testingTimeout: testing,
                                         wallTimeout: wall,
                                         collectorTimeout: collector),
            startedAt: start
        )
    }

    /// The collector process as a scan would report it, running for `elapsed` seconds.
    private func diagnose(elapsed: TimeInterval) -> ProcessRow {
        ProcessRow(pid: 66819, parent: 65263, elapsed: elapsed, command: Self.diagnoseCommand)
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

    @Test("the TC-72 timeline: a live simctl diagnose holds the kill off, and its exit rearms the run")
    func collectorDefersTheKillAndItsExitRearmsTheRun() {
        // Given: the 2026-09-08 iOS UI flat pass. The runner-launch denial prints at t0, xcodebuild
        // spawns its four-clone `simctl diagnose` one second later, and says nothing more.
        var state = makeState()
        let denial = "} (error = Error Domain=FBSOpenApplicationServiceErrorDomain Code=1"
            + " \"Simulator device failed to launch com.example.ApplicationUITests.xctrunner.\""
        state.observe(denial + "\n", at: start)

        // When: the OLD 300 s arm would have fired — but the collector is alive and 299 s old.
        state.observeCollector(diagnose(elapsed: 299), at: start.addingTimeInterval(300))
        let deferred = state.verdict(now: start.addingTimeInterval(300))

        // Then: no kill. The silence is a collection, and the log says which one and for how long.
        #expect(!deferred.isFatal)
        #expect(deferred == .deferred(kind: "simctl diagnose",
                                      command: CollectorClassifier.condense(Self.diagnoseCommand),
                                      seconds: 299))
        #expect(deferred.deferralLine?.hasPrefix(
            "▶ watchdog: deferring — xcodebuild child \"/Library/Developer/PrivateFrameworks/"
        ) == true)
        #expect(deferred.deferralLine?.hasSuffix("running (299 s)") == true)

        // When: the collector finishes at t0+420 and the next scan comes back empty.
        state.observeCollector(nil, at: start.addingTimeInterval(420))

        // Then: the ordinary 300 s arm restarts FROM THAT MOMENT — quiet at t0+719, fatal at t0+720.
        #expect(state.verdict(now: start.addingTimeInterval(719)) == .running)
        #expect(state.verdict(now: start.addingTimeInterval(720))
            == .silent(phase: .testing, seconds: 300, lastLine: state.lastLine))
    }

    @Test("a collector that overruns its own 600 s bound is killed, and the cause names it")
    func collectorOverrunIsStillKilled() {
        // Given: the same silence, with the collector still there past the 660 s ceiling.
        var state = makeState()
        state.observe("IDERunOperationWorkerFinished {\n", at: start)

        // When: the ceiling is reached.
        state.observeCollector(diagnose(elapsed: 659), at: start.addingTimeInterval(660))
        let verdict = state.verdict(now: start.addingTimeInterval(660))

        // Then: the deferral is not open-ended — the kill lands and says the collector overran.
        #expect(verdict.isFatal)
        #expect(verdict == .collectorOverran(kind: "simctl diagnose", seconds: 660))
        #expect(verdict.failureLine == "❌ xcodebuild silent 660 s while simctl diagnose ran"
            + " — collector overran its own bound; killed; host failure, not a test failure")
        #expect(verdict.deferralLine == nil)
    }

    @Test("with the deferral disabled the run is killed at 300 s even with a collector alive")
    func deferralCanBeTurnedOff() {
        // Given: `TEST_INACTIVITY_COLLECTOR_TIMEOUT=0` — the pre-TC-72 behaviour, kept as an escape.
        var state = makeState(collector: 0)
        state.observe("IDERunOperationWorkerFinished {\n", at: start)

        // When/Then: the collector is ignored and the testing arm fires as it did before.
        state.observeCollector(diagnose(elapsed: 299), at: start.addingTimeInterval(300))
        #expect(state.verdict(now: start.addingTimeInterval(300)).isFatal)
    }

    @Test("output makes any earlier collector scan stale, so silence is judged on first-hand liveness")
    func outputClearsTheCollector() {
        // Given: a run that deferred to a collector.
        var state = makeState()
        state.observe("IDERunOperationWorkerFinished {\n", at: start)
        state.observeCollector(diagnose(elapsed: 299), at: start.addingTimeInterval(300))

        // When: xcodebuild talks again.
        state.observe("Test case 'AppLaunchUITests/testLaunch()' passed\n", at: start.addingTimeInterval(310))

        // Then: the scan result is dropped — a stale collector must not excuse a later real hang.
        #expect(state.collector == nil)
        let quoted = "Test case 'AppLaunchUITests/testLaunch()' passed"
        #expect(state.verdict(now: start.addingTimeInterval(610))
            == .silent(phase: .testing, seconds: 300, lastLine: quoted))
    }

    @Test("a non-collector child of xcodebuild never excuses the silence")
    func nonCollectorChildDoesNotDefer() {
        // Given: the shape a real hang has — `xctest` parked, no collector anywhere (TC-33).
        var state = makeState()
        state.observe("IDERunOperationWorkerFinished {\n", at: start)
        let parked = "/Library/Developer/CoreSimulator/Devices/…/usr/bin/xctest"
        let xctest = ProcessRow(pid: 7112, parent: 65263, elapsed: 400, command: parked)

        // When/Then: the classifier does not know it, so nothing defers and the kill lands.
        #expect(CollectorClassifier.kind(of: xctest.command) == nil)
        state.observeCollector(CollectorClassifier.collector(among: [xctest]),
                               at: start.addingTimeInterval(300))
        #expect(state.verdict(now: start.addingTimeInterval(300)).isFatal)
    }

    @Test("the wall-cap failure line names the knob that produced it")
    func wallFailureLineNamesTheKnob() {
        // Given/When/Then: a lane that opted into a wall cap must be able to tell which limit fired.
        let line = InactivityWatchdogState.Verdict.wallExceeded(seconds: 1200).failureLine
        #expect(line == "❌ xcodebuild exceeded the TEST_WALL_TIMEOUT wall cap after 1200 s"
            + " — killed; host failure, not a test failure")
    }
}
