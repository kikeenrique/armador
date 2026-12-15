//
//  TestProcessVariablesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

// `.serialized`: two of these tests mutate this PROCESS's environment, which every other test in the
// bundle shares; they are the only place the clearing of an ambient record mode is exercised end to end.
@Suite("TestProcessVariables", .serialized)
struct TestProcessVariablesTests {
    @Test("an ordinary run exports nothing into the test process")
    func ordinaryRunExportsNothing() {
        // Given/When: neither record flag was passed.
        let variables = TestProcessVariables.variables(snapshotRecordMode: nil, replayRecordMode: nil)

        // Then: no `TEST_RUNNER_` variable is set, so both libraries fall back to their own defaults
        // (the plan below clears any ambient value).
        #expect(variables.isEmpty)
        #expect(TestProcessVariables.summary(snapshotRecordMode: nil, replayRecordMode: nil)
            == "off — snapshots: record missing (library default), replays: playback")
    }

    @Test("an ordinary run CLEARS both record variables, in both spellings")
    func ordinaryRunClearsTheRecordVariables() {
        // Given/When: neither record flag was passed, so nothing is requested.
        let plan = TestProcessVariables.environmentPlan(snapshotRecordMode: nil, replayRecordMode: nil)

        // Then: all eight managed names are present in the plan with a nil value — i.e. `unsetenv` — so
        // an ambient record mode cannot decide what a run writes, `snapshot-record`'s verify pass does
        // not inherit its record pass's mode, and no ambient Duo display or fixture copies reach the UI
        // tests.
        #expect(Set(plan.keys) == Set(TestProcessVariables.managedVariables))
        #expect(plan.values.allSatisfy { $0 == nil })
        #expect(TestProcessVariables.managedVariables.count == 8)
        #expect(Set(TestProcessVariables.managedVariables) == [
            "TEST_RUNNER_SNAPSHOT_TESTING_RECORD",
            "TEST_RUNNER_REPLAY_RECORD_MODE",
            "TEST_RUNNER_ARMADOR_DUO_DISPLAY",
            "TEST_RUNNER_ARMADOR_FIXTURE_COPIES",
            "SNAPSHOT_TESTING_RECORD",
            "REPLAY_RECORD_MODE",
            "ARMADOR_DUO_DISPLAY",
            "ARMADOR_FIXTURE_COPIES"
        ])
    }

    @Test("a --fixture-copies run hands the copies' folder to the test process, prefixed")
    func fixtureCopiesRunHandsItsFolderToTheTests() {
        // Given/When: `--fixture-copies` resolved to the run's copies folder, and no other flag.
        let plan = TestProcessVariables.environmentPlan(snapshotRecordMode: nil,
                                                        replayRecordMode: nil,
                                                        fixtureCopies: "/repo/build/TestFixtures-UITests")

        // Then: the prefixed name carries the absolute path, the unprefixed spelling is cleared, and
        // nothing else is set.
        #expect(plan["TEST_RUNNER_ARMADOR_FIXTURE_COPIES"] == "/repo/build/TestFixtures-UITests")
        #expect(plan["ARMADOR_FIXTURE_COPIES"] == String?.none)
        #expect(plan.values.compactMap(\.self).count == 1)
    }

    @Test("applying a run without --fixture-copies removes an ambient copies folder")
    func applyRemovesAnAmbientFixtureFolder() {
        // Given: a shell that still exports a copies folder from an app's own task, in both spellings.
        setenv("TEST_RUNNER_ARMADOR_FIXTURE_COPIES", "/elsewhere", 1)
        setenv("ARMADOR_FIXTURE_COPIES", "/elsewhere", 1)

        // When: a run without the flag applies its plan.
        TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: nil,
                                                                        replayRecordMode: nil))

        // Then: neither survives, so the UI tests find no stale copies.
        #expect(ProcessInfo.processInfo.environment["TEST_RUNNER_ARMADOR_FIXTURE_COPIES"] == nil)
        #expect(ProcessInfo.processInfo.environment["ARMADOR_FIXTURE_COPIES"] == nil)
    }

    @Test("a Duo run hands its display to the test process, prefixed, and clears the unprefixed spelling",
          arguments: [TestDevice.duoCover, .duoInner])
    func duoRunHandsItsDisplayToTheTests(device: TestDevice) {
        // Given/When: `--device duo-cover|duo-inner` and no record flag.
        let plan = TestProcessVariables.environmentPlan(snapshotRecordMode: nil,
                                                        replayRecordMode: nil,
                                                        duoDisplay: device.duoDisplay)

        // Then: the prefixed name carries the display the UI tests set with the hinge, the unprefixed
        // one is cleared, and the iPhone and iPad name no display, so their runs clear it too.
        #expect(plan["TEST_RUNNER_ARMADOR_DUO_DISPLAY"] == (device == .duoCover ? "cover" : "inner"))
        #expect(plan["ARMADOR_DUO_DISPLAY"] == String?.none)
        #expect(TestDevice.iPhone.duoDisplay == nil && TestDevice.iPad.duoDisplay == nil)
        #expect(TestProcessVariables.summary(snapshotRecordMode: nil, replayRecordMode: nil).hasPrefix("off"),
                "the Duo display is not a recording mode")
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
        // Replay's trait takes no `record:` — `provideScope` reads the variable inside the test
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
        // destructive, which is the order `--help` lists them in. A verify lane needs `never`: unset,
        // the library falls back to `missing` and writes a reference instead of failing.
        #expect(SnapshotRecordMode.allCases.map(\.rawValue) == ["never", "missing", "failed", "all"])
        #expect(SnapshotRecordMode(rawValue: "never") == .never)
    }

    @Test("applying an ordinary run's plan removes an AMBIENT record mode")
    func applyRemovesAnAmbientRecordMode() {
        // Given: a shell (or a CI `environment:` block) that exports a record mode, in both spellings.
        // `armador snapshot-record` is the same shape: its verify pass runs in the process whose record
        // pass set the variable.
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
        // Given/When/Then: exactly `Replay.RecordMode`'s cases, spelled its way — the flag
        // hands the value over verbatim, so a name of our own invention (`all` for `rewrite`, say)
        // would be rejected inside the test process, after the run had already started.
        #expect(ReplayRecordMode.allCases.map(\.rawValue) == ["none", "once", "rewrite"])
    }
}
