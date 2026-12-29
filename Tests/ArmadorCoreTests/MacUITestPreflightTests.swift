//
//  MacUITestPreflightTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("MacUITestPreflight")
struct MacUITestPreflightTests {
    /// The conditions of a Mac ready for a UI run: the runner's user at the console, its session on
    /// the console, the screen unlocked and the one display awake.
    private static let ready = MacUITestConditions(userName: "runner",
                                                   consoleUserName: "runner",
                                                   hasGUISession: true,
                                                   sessionOnConsole: true,
                                                   screenLocked: false,
                                                   onlineDisplays: 1,
                                                   awakeDisplays: 1,
                                                   mainDisplayScale: 2)

    // MARK: - Which runs it guards

    @Test("a macOS run of the UITests plan is guarded, also when it runs without building")
    func macOSUITestPlanApplies() {
        // Given: the lane's own line, `-testPlan UITests`, on macOS, in a mode that runs tests.
        let arguments = ["-testPlan", "UITests"]

        // When/Then: the preflight runs before it.
        #expect(MacUITestPreflight.applies(platform: .macOS, runsTests: true, arguments: arguments))
    }

    @Test("a macOS run scoped to a UI-test target is guarded without a plan")
    func macOSUITestTargetApplies() {
        // Given: a run that names one class of a `<Module>UITests` target, in either spelling.
        let joined = ["-only-testing:ApplicationUITests/AppLaunchUITests"]
        let split = ["-only-testing", "FeatureSample3DUITests"]

        // When/Then: both are UI runs.
        #expect(MacUITestPreflight.applies(platform: .macOS, runsTests: true, arguments: joined))
        #expect(MacUITestPreflight.applies(platform: .macOS, runsTests: true, arguments: split))
    }

    @Test("a build-for-testing run, a non-UI plan and the simulators are never guarded")
    func otherRunsDoNotApply() {
        // Given/When/Then: building only drives no app, so a locked Mac may build.
        #expect(!MacUITestPreflight.applies(platform: .macOS, runsTests: false, arguments: ["-testPlan", "UITests"]))
        // The Logic and Snapshot plans on the Mac drive no desktop app.
        #expect(!MacUITestPreflight.applies(platform: .macOS, runsTests: true, arguments: ["-testPlan", "Logic"]))
        #expect(!MacUITestPreflight.applies(platform: .macOS,
                                            runsTests: true,
                                            arguments: ["-testPlan", "Snapshot", "-only-testing:DesignSystemSnapshotTests"]))
        // A simulator's UI run drives the simulator, not this Mac's console.
        #expect(!MacUITestPreflight.applies(platform: .iOS, runsTests: true, arguments: ["-testPlan", "UITests"]))
        #expect(!MacUITestPreflight.applies(platform: .visionOS, runsTests: true, arguments: ["-testPlan", "UITests"]))
    }

    // MARK: - The verdict

    @Test("an unlocked, awake console of the runner's user is ready, and the line says so")
    func readyMacPasses() {
        // Given: every condition met. When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: Self.ready)

        // Then: the run goes on, and the line names what was read.
        #expect(verdict.proceeds, "a ready Mac must not block the run")
        #expect(!verdict.isWarning)
        #expect(verdict.line == "preflight: ok — runner on the console, screen unlocked, 1 of 1 display awake")
    }

    @Test("a locked screen blocks the run and says to unlock the Mac")
    func lockedScreenBlocks() {
        // Given: the console session's screen is locked.
        var conditions = Self.ready
        conditions.screenLocked = true

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: blocked, naming the lock and the remedy.
        #expect(!verdict.proceeds)
        #expect(verdict.line.contains("the screen is locked"), "got: \(verdict.line)")
        #expect(verdict.line.contains("unlock this Mac"), "got: \(verdict.line)")
    }

    @Test("every display asleep blocks the run and says to wake it")
    func sleepingDisplayBlocks() {
        // Given: the one display is asleep, so nothing on it is drawable.
        var conditions = Self.ready
        conditions.awakeDisplays = 0

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: blocked, naming the display.
        #expect(!verdict.proceeds)
        #expect(verdict.line.contains("the display is asleep"), "got: \(verdict.line)")
        #expect(verdict.line.contains("wake the display"), "got: \(verdict.line)")
    }

    @Test("a locked screen and a sleeping display are named together on one line")
    func lockedAndAsleepShareOneLine() {
        // Given: an idle Mac — locked, display asleep.
        var conditions = Self.ready
        conditions.screenLocked = true
        conditions.awakeDisplays = 0

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: one line, both conditions.
        #expect(!verdict.proceeds)
        #expect(!verdict.line.contains("\n"))
        #expect(verdict.line.contains("the screen is locked") && verdict.line.contains("the display is asleep"),
                "got: \(verdict.line)")
    }

    @Test("no user at the console blocks the run")
    func loginWindowBlocks() {
        // Given: the login window owns the console — nil, or the `loginwindow` name some releases report.
        for console in [String?.none, "loginwindow"] {
            var conditions = Self.ready
            conditions.consoleUserName = console

            // When: the verdict is taken.
            let verdict = MacUITestPreflight.verdict(for: conditions)

            // Then: blocked, asking for a login at the screen.
            #expect(!verdict.proceeds, "console \(console ?? "nil")")
            #expect(verdict.line.contains("no user is logged in on the console"), "got: \(verdict.line)")
        }
    }

    @Test("another user's console session blocks the run")
    func otherConsoleUserBlocks() {
        // Given: fast user switching put someone else on the console.
        var conditions = Self.ready
        conditions.consoleUserName = "someone"
        conditions.sessionOnConsole = false

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: blocked, naming both users.
        #expect(!verdict.proceeds)
        #expect(verdict.line.contains("the console belongs to someone, not runner"), "got: \(verdict.line)")
    }

    @Test("a session without the screen-lock key reads as unlocked: ready, with the ok line and no warning")
    func absentLockKeyReadsUnlocked() {
        // Given: a session dictionary without the undocumented lock key, which an unlocked session omits.
        var conditions = Self.ready
        conditions.screenLocked = nil

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: the run goes on with the plain ok line, not a warning about the lock.
        #expect(verdict.proceeds, "an unlocked Mac must not block the run")
        #expect(!verdict.isWarning, "got: \(verdict.line)")
        #expect(verdict.line == "preflight: ok — runner on the console, screen unlocked, 1 of 1 display awake")
    }

    @Test("a lock key that reads false is unlocked, the same ok line")
    func falseLockKeyReadsUnlocked() {
        // Given: the session carries the lock key with a false value.
        var conditions = Self.ready
        conditions.screenLocked = false

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: ready, with no warning.
        #expect(verdict.proceeds)
        #expect(!verdict.isWarning, "got: \(verdict.line)")
        #expect(verdict.line.hasPrefix("preflight: ok"), "got: \(verdict.line)")
    }

    @Test("without a session dictionary the screen lock stays unknown, a warning and a run")
    func noSessionLeavesLockUnknown() {
        // Given: a shell outside the GUI session — no session dictionary, so no lock key to read.
        var conditions = Self.ready
        conditions.hasGUISession = false
        conditions.sessionOnConsole = nil
        conditions.screenLocked = nil

        // When: the verdict is taken.
        let verdict = MacUITestPreflight.verdict(for: conditions)

        // Then: the run goes on, warned that the lock is unknown.
        #expect(verdict.proceeds)
        #expect(verdict.isWarning)
        #expect(verdict.line.contains("the screen lock is unknown"), "got: \(verdict.line)")
    }

    @Test("the main display's scale never changes the UI verdict", arguments: [1, nil] as [Double?])
    func displayScaleDoesNotStopUIRuns(scale: Double?) {
        // Given: a ready Mac whose main display has a scale of 1, or one that could not be read.
        var conditions = Self.ready
        conditions.mainDisplayScale = scale

        // When/Then: a UI run compares no pixels, so the verdict is the ready Mac's.
        #expect(MacUITestPreflight.verdict(for: conditions) == MacUITestPreflight.verdict(for: Self.ready))
    }

    @Test("no window-server session or no online display fails open with a warning")
    func unreadableStateWarns() {
        // Given: a shell outside the GUI session (no session dictionary), and a Mac with no display.
        var noSession = Self.ready
        noSession.hasGUISession = false
        noSession.sessionOnConsole = nil
        noSession.screenLocked = nil
        var headless = Self.ready
        headless.onlineDisplays = 0
        headless.awakeDisplays = 0

        // When/Then: the console user is still checked, the rest is a warning, and both runs go on.
        for conditions in [noSession, headless] {
            let verdict = MacUITestPreflight.verdict(for: conditions)
            #expect(verdict.proceeds, "got: \(verdict.line)")
            #expect(verdict.isWarning, "got: \(verdict.line)")
        }
    }
}
