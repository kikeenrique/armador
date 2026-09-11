//
//  TestProcessVariablesTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

// `.serialized`: two of these tests mutate this PROCESS's environment, which every other test in the
// bundle shares. They are the only tests here that touch shared state, and they are also the only place
// the clearing half of the fix can be exercised end to end.
@Suite("TestProcessVariables", .serialized)
struct TestProcessVariablesTests {
    @Test("an ordinary run exports nothing into the test process")
    func ordinaryRunExportsNothing() {
        // Given/When: neither record flag was passed.
        let variables = TestProcessVariables.variables(snapshotRecordMode: nil, replayRecordMode: nil)

        // Then: no `TEST_RUNNER_` variable at all — so both libraries fall back to their own default,
        // which is verify and play back. This is the behaviour change from `ReplayForwarding`, which
        // re-exported whatever `REPLAY_RECORD_MODE` the ambient shell carried — so a stray `rewrite` in
        // a developer's environment could have rewritten every fixture a run touched.
        #expect(variables.isEmpty)
        #expect(TestProcessVariables.summary(snapshotRecordMode: nil, replayRecordMode: nil)
            == "off — snapshots: record missing (library default), replays: playback")
    }

    @Test("an ordinary run CLEARS both record variables, in both spellings")
    func ordinaryRunClearsTheRecordVariables() {
        // Given/When: neither record flag was passed, so nothing is requested.
        let plan = TestProcessVariables.environmentPlan(snapshotRecordMode: nil, replayRecordMode: nil)

        // Then: all four managed names are present in the plan with a nil value — i.e. `unsetenv`.
        // Exporting only what a flag asked for is what let an ambient
        // `TEST_RUNNER_REPLAY_RECORD_MODE=rewrite` rewrite every archive a run reached while the banner
        // said `recording: off`, and let `armador snapshot-record`'s verify pass inherit the record
        // mode of the record pass it shares a process with (review finding 9.1).
        #expect(Set(plan.keys) == Set(TestProcessVariables.managedVariables))
        #expect(plan.values.allSatisfy { $0 == nil })
        #expect(TestProcessVariables.managedVariables.count == 4)
        #expect(Set(TestProcessVariables.managedVariables) == [
            "TEST_RUNNER_SNAPSHOT_TESTING_RECORD",
            "TEST_RUNNER_REPLAY_RECORD_MODE",
            "SNAPSHOT_TESTING_RECORD",
            "REPLAY_RECORD_MODE"
        ])
    }

    @Test("a recording run sets the prefixed name and still clears the unprefixed one",
          arguments: SnapshotRecordMode.allCases)
    func recordingRunClearsTheUnprefixedSpelling(mode: SnapshotRecordMode) {
        // Given/When: `--record-snapshots <mode>` and no Replay flag.
        let plan = TestProcessVariables.environmentPlan(snapshotRecordMode: mode, replayRecordMode: nil)

        // Then: the prefixed name carries the mode; the unprefixed spelling — which a native macOS test
        // process would inherit directly — is cleared, because it is never how armador delivers a mode.
        // Replay's pair is cleared entirely, so the flags stay independent.
        #expect(plan["TEST_RUNNER_SNAPSHOT_TESTING_RECORD"] == mode.rawValue)
        #expect(plan["SNAPSHOT_TESTING_RECORD"] == String?.none)
        #expect(plan["TEST_RUNNER_REPLAY_RECORD_MODE"] == String?.none)
        #expect(plan["REPLAY_RECORD_MODE"] == String?.none)
    }

    @Test("--record-snapshots sets the SnapshotTesting variable, prefixed", arguments: SnapshotRecordMode.allCases)
    func recordingSnapshots(mode: SnapshotRecordMode) {
        // Given/When: each of the three modes, with the Replay flag unpassed.
        let variables = TestProcessVariables.variables(snapshotRecordMode: mode, replayRecordMode: nil)

        // Then: the `TEST_RUNNER_`-prefixed name (without it xcodebuild strips the variable before the
        // simulator test process ever sees it) carrying the mode verbatim — and NOTHING else.
        #expect(variables == ["TEST_RUNNER_SNAPSHOT_TESTING_RECORD": mode.rawValue])
        #expect(SnapshotRecordMode.testRunnerVariable == "TEST_RUNNER_SNAPSHOT_TESTING_RECORD")
    }

    @Test("--record-replays sets Replay's variable, prefixed", arguments: ReplayRecordMode.allCases)
    func recordingReplays(mode: ReplayRecordMode) {
        // Given/When: each of Replay's three modes, with the snapshot flag unpassed.
        let variables = TestProcessVariables.variables(snapshotRecordMode: nil, replayRecordMode: mode)

        // Then: Replay's own variable under the `TEST_RUNNER_` prefix, carrying the mode verbatim.
        // Replay 0.6.0's trait takes no `record:` — `provideScope` reads the variable inside the test
        // process — so this is the only way a run can ask for recording from the command line.
        #expect(variables == ["TEST_RUNNER_REPLAY_RECORD_MODE": mode.rawValue])
        #expect(ReplayRecordMode.testRunnerVariable == "TEST_RUNNER_REPLAY_RECORD_MODE")
        #expect(TestProcessVariables.summary(snapshotRecordMode: nil, replayRecordMode: mode)
            == "replays \(mode.rawValue) (set by armador, never by hand)")
    }

    @Test("both flags together export both variables and say so in one line")
    func recordingBoth() {
        // Given/When: a run that re-records missing references AND missing archives.
        let variables = TestProcessVariables.variables(snapshotRecordMode: .missing,
                                                       replayRecordMode: .once)

        // Then: two independent variables — neither flag implies the other, because a run that needs a
        // fresh HAR is not a run that needs a fresh reference image.
        #expect(variables == [
            "TEST_RUNNER_SNAPSHOT_TESTING_RECORD": "missing",
            "TEST_RUNNER_REPLAY_RECORD_MODE": "once"
        ])
        #expect(TestProcessVariables.summary(snapshotRecordMode: .missing, replayRecordMode: .once)
            == "snapshots missing, replays once (set by armador, never by hand)")
    }

    @Test("all FOUR of the library's record modes are reachable, strictest first")
    func snapshotModeNames() {
        // Given/When/Then: the four values are exactly what `SnapshotTestingConfiguration.Record`
        // accepts, so the flag can hand them over verbatim; `allCases` runs strictest → most
        // destructive, which is the order `--help` lists them in. `never` is what a verify lane needs
        // and had no spelling until 2026-09-10 (review finding 9.2): with the variable unset the
        // library falls back to `missing`, so a plain verify run WROTE a reference for any assertion
        // that had none instead of failing.
        #expect(SnapshotRecordMode.allCases.map(\.rawValue) == ["never", "missing", "failed", "all"])
        #expect(SnapshotRecordMode(rawValue: "never") == .never)
    }

    @Test("applying an ordinary run's plan removes an AMBIENT record mode")
    func applyRemovesAnAmbientRecordMode() {
        // Given: a shell (or a CI `environment:` block) that exports a record mode, in both spellings.
        // This is also the shape `armador snapshot-record` produced on itself: its record pass sets the
        // variable, and its verify pass runs in the SAME process, so the verify pass used to inherit it.
        setenv("TEST_RUNNER_SNAPSHOT_TESTING_RECORD", "all", 1)
        setenv("TEST_RUNNER_REPLAY_RECORD_MODE", "rewrite", 1)
        setenv("SNAPSHOT_TESTING_RECORD", "all", 1)
        setenv("REPLAY_RECORD_MODE", "rewrite", 1)

        // When: an invocation that passed neither flag applies its plan.
        TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: nil,
                                                                        replayRecordMode: nil))

        // Then: none of the four survives, so the spawned xcodebuild inherits no record mode and the
        // `▶ recording: off` banner is true of the environment the test process will actually see.
        for name in TestProcessVariables.managedVariables {
            #expect(ProcessInfo.processInfo.environment[name] == nil,
                    "\(name) survived an ordinary run's plan")
        }
    }

    @Test("applying a verify plan replaces an ambient record mode with `never`")
    func applyVerifyPlanPinsNever() {
        // Given: an ambient `all` again — the worst case, because it overwrites every reference reached.
        setenv("TEST_RUNNER_SNAPSHOT_TESTING_RECORD", "all", 1)
        defer { TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: nil,
                                                                                replayRecordMode: nil)) }

        // When: the verify lane's own plan is applied (`test-snapshot` and `snapshot-record`'s second
        // pass both pass `--record-snapshots never` explicitly).
        TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: .never,
                                                                        replayRecordMode: nil))

        // Then: the test process is asked for the library's strict mode, so a missing reference fails
        // instead of being written — which the unset default (`missing`) would not do.
        #expect(ProcessInfo.processInfo.environment["TEST_RUNNER_SNAPSHOT_TESTING_RECORD"] == "never")
        #expect(ProcessInfo.processInfo.environment["SNAPSHOT_TESTING_RECORD"] == nil)
    }

    @Test("the Replay modes are Replay's own three names, `once` the safe one")
    func replayModeNames() {
        // Given/When/Then: exactly `Replay.RecordMode`'s cases in 0.6.0, spelled its way — the flag
        // hands the value over verbatim, so a name of our own invention (`all` for `rewrite`, say)
        // would be rejected inside the test process, after the run had already started.
        #expect(ReplayRecordMode.allCases.map(\.rawValue) == ["none", "once", "rewrite"])
    }
}
