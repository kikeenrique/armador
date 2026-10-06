//
//  MicrophonePromptMatcher.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The pure part of `armador sim-answer-microphone-prompt` (TC-123 — a CI experiment the owner authorized,
//  pending Codemagic's image fix): given what one window says and which buttons it has, decide whether it
//  is the "Allow "SimulatorTrampoline.xpc" to access your microphone?" prompt and which button answers it.
//  The rule is narrow on purpose, because pressing a button in the wrong system dialog is worse than
//  pressing nothing: the window's texts must mention BOTH `SimulatorTrampoline` and `microphone`, and the
//  button's whole title must be `Allow` (or, failing that, `OK`) — compared whole, so "Don't Allow" never
//  matches `Allow`.
//

import Foundation

public enum MicrophonePromptMatcher {
    /// The apps whose windows are read. `com.apple.UserNotificationCenter` draws this prompt — the owner
    /// watched it do so over VNC on Codemagic (TC-123, 2026-10-02): `tccd` is a daemon with no windows of
    /// its own and raises the alert through it. `com.apple.coreservices.uiagent` (CoreServicesUIAgent)
    /// draws other system consent alerts and is read defensively, in case a macOS release moves this one;
    /// the text rule above keeps any other alert of either app untouched.
    public static let hostBundleIdentifiers = ["com.apple.UserNotificationCenter", "com.apple.coreservices.uiagent"]

    /// The same apps' process names, for a `pgrep -x` look-up beside the bundle-id one: an agent app that
    /// LaunchServices does not list is still found by name.
    public static let hostProcessNames = ["UserNotificationCenter", "CoreServicesUIAgent"]

    /// The words that must all appear (case-insensitive) somewhere in the window's texts.
    public static let requiredWords = ["simulatortrampoline", "microphone"]

    /// The button titles the clicker may press, in order of preference.
    public static let acceptableButtonTitles = ["allow", "ok"]

    /// Decide what to do about a window that shows `texts` (its title and static texts) and has buttons
    /// titled `buttonTitles`, in the order the window lists them.
    public static func decision(texts: [String], buttonTitles: [String]) -> MicrophonePromptDecision {
        let text = texts.joined(separator: " ").lowercased()
        guard requiredWords.allSatisfy({ text.contains($0) }) else {
            return .notThePrompt
        }
        let normalized = buttonTitles.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        for wanted in acceptableButtonTitles {
            if let index = normalized.firstIndex(of: wanted) {
                return .press(index: index, title: buttonTitles[index])
            }
        }
        return .noAcceptableButton
    }

    /// The process ids in `pgrep`'s output, one per line; anything that is not a number is ignored.
    public static func processIdentifiers(fromPgrepOutput output: String) -> [Int32] {
        output
            .split(whereSeparator: \.isNewline)
            .compactMap { Int32($0.trimmingCharacters(in: .whitespaces)) }
    }

    /// `text` on one line and at most `limit` characters, with `…` when cut — for the log.
    public static func truncated(_ text: String, limit: Int = 120) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        guard line.count > limit else {
            return line
        }
        return String(line.prefix(limit)) + "…"
    }
}
