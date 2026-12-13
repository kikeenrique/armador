//
//  MacUITestPreflight.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Whether this Mac can host a macOS UI-test run before one starts.
///
/// XCTest drives the real app on the real desktop: on a locked screen, a sleeping display or a console
/// owned by nobody it cannot bring the app to the foreground, and every test fails after its own
/// timeout (`reference/gotchas.md` § *A macOS UI run on a locked or sleeping Mac fails in bulk*). The verdict blocks
/// only on a value that was read; a value the reader could not get is a warning, never a false red
/// (specs/build-and-commands.md § Tests, *The macOS UI preflight*).
public enum MacUITestPreflight {
    /// The name the console reports while the login window owns it, on releases that report one.
    static let loginWindowUserName = "loginwindow"

    /// Whether `armador test` runs the preflight: a macOS run that runs tests (with or without
    /// building) and is a UI run — the `UITests` plan, or a selector naming a `<Module>UITests` target.
    ///
    /// - Parameters:
    ///   - platform: The platform under test; the simulators drive no desktop of this Mac.
    ///   - runsTests: Whether the build mode runs tests; building only needs no desktop.
    ///   - arguments: The xcodebuild arguments forwarded verbatim.
    public static func applies(platform: Platform, runsTests: Bool, arguments: [String]) -> Bool {
        guard platform == .macOS, runsTests else {
            return false
        }
        let uiSuffix = TestKind.ui.directory
        if TestInvocation.testPlan(in: arguments) == uiSuffix {
            return true
        }
        return selectedTargets(in: arguments).contains { $0.hasSuffix(uiSuffix) }
    }

    /// The target of every `-only-testing` selector, in the single-token (`-only-testing:T/C`) and the
    /// two-token (`-only-testing T/C`) spelling.
    static func selectedTargets(in arguments: [String]) -> [String] {
        let flag = "-only-testing"
        var identifiers: [String] = []
        for (index, argument) in arguments.enumerated() {
            if argument.hasPrefix(flag + ":") {
                identifiers.append(String(argument.dropFirst(flag.count + 1)))
            } else if argument == flag, index + 1 < arguments.count {
                identifiers.append(arguments[index + 1])
            }
        }
        return identifiers.map { String($0.prefix { $0 != "/" }) }
    }

    /// The verdict on `conditions`: blocked when a read condition fails, every failure named on the one
    /// line; ready with a warning when a condition could not be read; ready otherwise.
    public static func verdict(for conditions: MacUITestConditions) -> MacUITestPreflightVerdict {
        let failures = failedConditions(conditions)
        if !failures.isEmpty {
            return .blocked("preflight: macOS UI tests cannot drive this Mac — \(failures.joined(separator: "; ")). "
                + "XCTest needs an unlocked, awake console session of \(conditions.userName); "
                + "nothing was built or run")
        }
        let displays = "\(conditions.awakeDisplays) of \(conditions.onlineDisplays) display"
            + (conditions.onlineDisplays == 1 ? "" : "s") + " awake"
        let unknowns = unknownConditions(conditions)
        if !unknowns.isEmpty {
            return .readyWithWarning("preflight: \(conditions.userName) on the console; \(unknowns.joined(separator: "; ")) "
                + "— the run goes on, and a \"Failed to activate application\" red means the Mac was not usable")
        }
        return .ready("preflight: ok — \(conditions.userName) on the console, screen unlocked, \(displays)")
    }

    /// Each read condition that fails, with what to do about it.
    static func failedConditions(_ conditions: MacUITestConditions) -> [String] {
        let user = conditions.userName
        guard let console = conditions.consoleUserName, console != loginWindowUserName else {
            return ["no user is logged in on the console (log in as \(user) at this Mac's screen)"]
        }
        guard console == user else {
            return ["the console belongs to \(console), not \(user) (switch to \(user)'s session at this Mac's screen)"]
        }
        guard conditions.sessionOnConsole != false else {
            return ["this window-server session is not the one on the console (run from \(user)'s console session)"]
        }
        var failures: [String] = []
        if conditions.screenLocked == true {
            failures.append("the screen is locked (unlock this Mac)")
        }
        if conditions.onlineDisplays > 0, conditions.awakeDisplays == 0 {
            failures.append("the display is asleep (wake the display: press a key or move the mouse)")
        }
        return failures
    }

    /// Each condition the reader could not get. A session without the lock key is not one of them: an
    /// unlocked session omits the key, so its absence reads as unlocked.
    static func unknownConditions(_ conditions: MacUITestConditions) -> [String] {
        var unknowns: [String] = []
        if !conditions.hasGUISession {
            unknowns.append("this process has no window-server session, so the screen lock is unknown")
        }
        if conditions.onlineDisplays == 0 {
            unknowns.append("no online display, so display sleep is unknown")
        }
        return unknowns
    }
}
