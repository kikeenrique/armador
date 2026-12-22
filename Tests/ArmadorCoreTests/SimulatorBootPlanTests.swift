//
//  SimulatorBootPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The decisions behind `SimulatorBoot` — which `simctl boot` results are tolerated, and when the boot
/// wait's deadline has run out — fed with the exact text `simctl` prints (gotchas § *`simctl boot`*
/// *failing with EINVAL, then silence*).
@Suite("SimulatorBootPlan — boot, already booted, or fail fast")
struct SimulatorBootPlanTests {
    private let udid = "EF0AF5B0-0000-4000-8000-000000000000"

    /// What `simctl boot` prints when it fails with EINVAL.
    private let invalidArgument = """
    An error was encountered processing the command (domain=NSPOSIXErrorDomain, code=22):
    The operation couldn’t be completed. Invalid argument
    """

    /// What `simctl boot` prints (exit 149) for a device that is already booted.
    private let alreadyBooted = """
    An error was encountered processing the command (domain=com.apple.CoreSimulator.SimError, code=405):
    Unable to boot device in current state: Booted
    """

    @Test("a device listed Booted before the call was already running, and no boot is issued")
    func listedBootedBeforeTheCallWasAlreadyRunning() {
        // Given: simctl list devices reports the device Booted before any boot call.
        // When: the state before the boot is weighed.
        let outcome = SimulatorBootPlan.outcomeBeforeBoot(listedState: "Booted")

        // Then: the run did not boot it, whatever simctl boot would have answered.
        #expect(outcome == .alreadyBooted)
        #expect(TestDeviceBootPolicy.deviceLine(outcome ?? .booted, use: .direct).contains("was already running"))
    }

    @Test("a device listed Shutdown, or not read, before the call is booted by the run",
          arguments: ["Shutdown", nil] as [String?])
    func notListedBootedIsBootedByTheRun(state: String?) {
        // Given: the device is off before the call, or its state could not be read.
        // When: the state before the boot is weighed, and the boot then exits 0.
        let before = SimulatorBootPlan.outcomeBeforeBoot(listedState: state)
        let outcome = before ?? SimulatorBootPlan.classify(exitCode: 0, output: "", listedState: nil)

        // Then: the boot runs, and the run says it booted the device.
        #expect(before == nil)
        #expect(TestDeviceBootPolicy.deviceLine(outcome, use: .direct).contains("booted by this run, left running"))
    }

    @Test("a zero exit is a boot this run started")
    func zeroExitBoots() {
        // Given/When: simctl boot exited 0.
        let outcome = SimulatorBootPlan.classify(exitCode: 0, output: "", listedState: nil)

        // Then: nothing else is consulted — it booted.
        #expect(outcome == .booted)
    }

    @Test("the CI signature — EINVAL on a device listed Shutdown — is a failure, never tolerated")
    func invalidArgumentOnShutdownFails() {
        // Given: simctl boot failed with EINVAL, and the list shows the device still down.
        // When: the result is classified.
        let outcome = SimulatorBootPlan.classify(exitCode: 1, output: invalidArgument, listedState: "Shutdown")

        // Then: it is a failure — waiting on this device would hang the step until CI kills it.
        #expect(outcome == .failed)
    }

    @Test("a refusal on a device simctl lists as Booted is the already-booted success")
    func listedBootedIsTolerated() {
        // Given: simctl boot exited non-zero, and the list reports the device Booted.
        // When: the result is classified.
        let outcome = SimulatorBootPlan.classify(exitCode: 149, output: alreadyBooted, listedState: "Booted")

        // Then: the device is up, which is all a boot is for.
        #expect(outcome == .alreadyBooted)
    }

    @Test("the listed state wins over the message: 'current state: Booted' on a device now Shutdown fails")
    func listedStateBeatsMessage() {
        // Given: simctl's already-booted text, but the device has since been listed Shutdown.
        // When: the result is classified.
        let outcome = SimulatorBootPlan.classify(exitCode: 149, output: alreadyBooted, listedState: "Shutdown")

        // Then: the device's actual state decides — it is not booted, so the boot failed.
        #expect(outcome == .failed)
    }

    @Test("with no listed state, simctl's own already-booted message is tolerated and any other is not")
    func messageDecidesWithoutListedState() {
        // Given: the list read gave nothing (nil state).
        // When: the two messages are classified.
        let booted = SimulatorBootPlan.classify(exitCode: 149, output: alreadyBooted, listedState: nil)
        let invalid = SimulatorBootPlan.classify(exitCode: 1, output: invalidArgument, listedState: nil)

        // Then: only the already-booted wording is the success.
        #expect(booted == .alreadyBooted)
        #expect(invalid == .failed)
    }

    @Test("the boot wait has time left before its deadline and none at or after it")
    func remainingWaitExpires() {
        // Given: a deadline 300 s after a start, on the monotonic clock.
        let start = ContinuousClock.now
        let deadline = start.advanced(by: .seconds(SimulatorBootPlan.bootWaitLimit))

        // When: the remaining wait is read before, at and after the deadline.
        let early = SimulatorBootPlan.remainingWait(until: deadline, now: start.advanced(by: .seconds(13)))
        let atDeadline = SimulatorBootPlan.remainingWait(until: deadline, now: deadline)
        let late = SimulatorBootPlan.remainingWait(until: deadline, now: deadline.advanced(by: .seconds(1)))

        // Then: the next step runs on what is left, and an expired deadline gives it nothing to run on.
        #expect(early == SimulatorBootPlan.bootWaitLimit - 13)
        #expect(atDeadline == nil, "the deadline itself is expired")
        #expect(late == nil)
    }

    @Test("the bound sits well above the slowest green boot measured (about 55 s) and stays within minutes")
    func boundIsFromEvidence() {
        // Given/When: the configured bound.
        let limit = SimulatorBootPlan.bootWaitLimit

        // Then: a healthy slow boot never trips it, and a dead one is red within minutes.
        #expect(limit >= 4 * 55, "a slow-but-healthy boot must fit several times over")
        #expect(limit <= 10 * 60, "no CI step carries a time limit, so this bound is what ends a dead boot")
    }

    @Test("the device's state is read from its own section of `simctl list devices`, by UDID")
    func listedStateByUDID() {
        // Given: a list with the device on the pinned runtime, and another device on a newer one.
        let output = """
        == Devices ==
        -- visionOS 26.5 --
            Apple Vision Pro (exampleapp-1-first) (\(udid)) (Shutdown)
        -- visionOS 27.0 --
            Apple Vision Pro (11111111-1111-1111-1111-111111111111) (Booted)
        """

        // When: the state is read for the device, and for a UDID the section does not list.
        let state = SimulatorBootPlan.listedState(ofUDID: udid, heading: "visionOS", osVersion: "26.5", inListOutput: output)
        let missing = SimulatorBootPlan.listedState(ofUDID: "11111111-1111-1111-1111-111111111111",
                                                    heading: "visionOS",
                                                    osVersion: "26.5",
                                                    inListOutput: output)

        // Then: the device's own state comes back, and another runtime's device is not listed here.
        #expect(state == "Shutdown")
        #expect(missing == nil)
    }

    @Test("a failed boot's error names the UDID, simctl's exit status and text, and the device's state")
    func bootFailedDiagnosis() {
        // Given: the EINVAL failure, on a device listed Shutdown.
        let error = SimulatorBootError.bootFailed(udid: udid, exitCode: 1, output: invalidArgument, state: "Shutdown")

        // When: it is described.
        let message = error.description

        // Then: the log carries everything needed to diagnose it.
        #expect(message.contains(udid), "the UDID")
        #expect(message.contains("exit 1"), "simctl's exit status")
        #expect(message.contains("Invalid argument"), "simctl's own text")
        #expect(message.contains("state: Shutdown"), "the device's listed state")
    }

    @Test("a stopped `simctl boot` is named with the bound it had, and the budget only as the budget")
    func bootStoppedDiagnosis() {
        // Given: `simctl boot` stopped after the 298 s left to it, once with a listed state and once without.
        let step = SimulatorBootError.TimedOutStep.stopped(.boot, bound: 298)

        // When: both errors are described.
        let listed = SimulatorBootError.timedOut(udid: udid, step: step, limit: 300, state: "Shutdown").description
        let unlisted = SimulatorBootError.timedOut(udid: udid, step: step, limit: 300, state: nil).description

        // Then: the command, its own bound and the state are stated, a state that was not read included.
        #expect(listed == """
        `simctl boot \(udid)` was stopped at its 298 s bound (boot + wait budget: 300 s) — state: Shutdown.
        """)
        #expect(unlisted.contains("not listed by `simctl list devices`"))
    }

    @Test("a stopped `simctl bootstatus` on a device still booting is named with the bound it had")
    func bootstatusStoppedDiagnosis() {
        // Given: `simctl bootstatus` stopped after the 287.6 s left to it, on a device listed Booting.
        let error = SimulatorBootError.timedOut(udid: udid,
                                                step: .stopped(.bootstatus, bound: 287.6),
                                                limit: 300,
                                                state: "Booting")

        // When/Then: the message names that command and its bound, rounded as the line before it rounds.
        #expect(error.description == """
        `simctl bootstatus \(udid)` was stopped at its 288 s bound (boot + wait budget: 300 s) — state: Booting.
        """)
    }

    @Test("a stopped `simctl bootstatus` on a device listed Booted does not claim the device is not booted")
    func bootstatusStoppedOnBootedDevice() {
        // Given: `simctl bootstatus` stopped at its bound, on a device the list reports as Booted.
        let error = SimulatorBootError.timedOut(udid: udid,
                                                step: .stopped(.bootstatus, bound: 299),
                                                limit: 300,
                                                state: "Booted")

        // When: it is described.
        let message = error.description

        // Then: it says what is known, the listed state, and what was not confirmed, with the real bound.
        #expect(message == """
        simulator \(udid) is listed as booted, but `simctl bootstatus` did not confirm that the boot \
        finished within 299 s and was stopped (boot + wait budget: 300 s).
        """)
        #expect(!message.contains("did not finish booting"))
    }

    @Test("a budget spent before a command could start names that command and claims no bound for it",
          arguments: [SimulatorBootError.BootCommand.boot, .bootstatus])
    func budgetSpentDiagnosis(command: SimulatorBootError.BootCommand) {
        // Given: the 300 s are gone before the command starts.
        let error = SimulatorBootError.timedOut(udid: udid, step: .notStarted(command), limit: 300, state: "Booted")

        // When/Then: the message says the command never ran, and the only figure is the budget.
        #expect(error.description == """
        the 300 s boot + wait budget of simulator \(udid) was spent before `\(command.rawValue)` could \
        start — state: Booted.
        """)
    }

    @Test("the line before the boot names the device, keeps its identifier and the bound, and claims no boot")
    func startLineIsTrueEitherWay() {
        // Given/When: the line printed before `simctl boot`, whose answer alone tells the state.
        let line = SimulatorBootPlan.startLine(name: "Example Phone", udid: udid)

        // Then: it leads with the name, carries the identifier and the 300 s bound, and says nothing a
        // device that already runs would make false.
        #expect(line == "→ making sure Example Phone is booted (\(udid); boot + wait bounded at 300 s)")
        #expect(!line.contains("booting"))
    }

    @Test("an already-running device and a started boot each get their own line, by name")
    func outcomeLinesNameTheDevice() {
        // Given/When: the lines for each outcome of `simctl boot`.
        let already = SimulatorBootPlan.alreadyBootedLine(name: "Example Watch")
        let waiting = SimulatorBootPlan.waitLine(name: "Example Watch", remaining: 287.6)

        // Then: both name the device, never its identifier, and the wait keeps the seconds left.
        #expect(already == "✓ Example Watch is already booted")
        #expect(waiting == "→ waiting for Example Watch to finish booting (288 s left)")
    }

    @Test("the check of a device that was already running is announced, and a started boot keeps its line")
    func bootstatusIsNeverSilent() {
        // Given: a device that was already running, and one this run booted, each about to be waited on.
        // When: the line before `simctl bootstatus` is chosen for each.
        let running = SimulatorBootPlan.bootstatusLine(after: .alreadyBooted, name: "Example Phone", remaining: 299.4)
        let started = SimulatorBootPlan.bootstatusLine(after: .booted, name: "Example Phone", remaining: 287.6)

        // Then: each says what is true of its device, with the seconds the command has.
        #expect(running == "→ checking that Example Phone has finished booting (299 s left)")
        #expect(started == "→ waiting for Example Phone to finish booting (288 s left)")
    }
}
