//
//  MicrophonePromptMatcherTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// The decision behind `sim-answer-microphone-prompt`: press only "Allow" (or "OK") in a window that names
/// both SimulatorTrampoline and the microphone — never "Don't Allow", never another app's dialog.
@Suite("MicrophonePromptMatcher — which button, if any, answers the simulator's microphone prompt")
struct MicrophonePromptMatcherTests {
    static let promptTexts = [
        "Allow \u{201C}SimulatorTrampoline.xpc\u{201D} to access your microphone?",
        "This app needs microphone access for the simulator."
    ]

    @Test("the prompt's Allow is pressed, not the Don't Allow before it", arguments: [
        ["Don't Allow", "Allow"],
        ["Don\u{2019}t Allow", "Allow"],
        ["Allow", "Don't Allow"]
    ])
    func pressesAllow(buttons: [String]) {
        // Given: the prompt's texts and its two buttons, in either order, with either apostrophe.
        // When: decided.
        let decision = MicrophonePromptMatcher.decision(texts: Self.promptTexts, buttonTitles: buttons)

        // Then: the button titled exactly Allow.
        let index = buttons.firstIndex(of: "Allow") ?? -1
        #expect(decision == .press(index: index, title: "Allow"))
    }

    @Test("matching ignores case and surrounding spaces in texts and titles")
    func caseInsensitive() {
        // Given: upper-case text and a padded lower-case button.
        let decision = MicrophonePromptMatcher.decision(
            texts: ["ALLOW SIMULATORTRAMPOLINE.XPC TO ACCESS YOUR MICROPHONE?"],
            buttonTitles: ["Don't Allow", "  allow "]
        )

        // Then: the padded allow is chosen, with its original title.
        #expect(decision == .press(index: 1, title: "  allow "))
    }

    @Test("OK is pressed only when there is no Allow")
    func acceptsOK() {
        // Given: the prompt with OK and Cancel. When / Then: OK.
        #expect(MicrophonePromptMatcher.decision(texts: Self.promptTexts, buttonTitles: ["Cancel", "OK"])
            == .press(index: 1, title: "OK"))
        // Given: both OK and Allow. When / Then: Allow wins.
        #expect(MicrophonePromptMatcher.decision(texts: Self.promptTexts, buttonTitles: ["OK", "Allow"])
            == .press(index: 1, title: "Allow"))
    }

    @Test("the prompt with only Don't Allow (or nothing) has no acceptable button", arguments: [
        ["Don't Allow"],
        [String](),
        ["Allow Once Only", "Open System Settings"]
    ])
    func noAcceptableButton(buttons: [String]) {
        // Given: the prompt's texts but no Allow or OK. When / Then: nothing is pressed.
        #expect(MicrophonePromptMatcher.decision(texts: Self.promptTexts, buttonTitles: buttons) == .noAcceptableButton)
    }

    @Test("other dialogs are never touched, even with an Allow button", arguments: [
        // Another app asking for the microphone.
        ["Allow \u{201C}Zoom\u{201D} to access your microphone?"],
        // The simulator asking for something else.
        ["Allow \u{201C}SimulatorTrampoline.xpc\u{201D} to access your camera?"],
        // A different consent alert.
        ["\u{201C}Terminal\u{201D} would like to control this computer using accessibility features."],
        // No text at all.
        [String]()
    ])
    func otherDialogs(texts: [String]) {
        // Given: a window that is not the simulator's microphone prompt, with Allow on it.
        // When: decided.
        let decision = MicrophonePromptMatcher.decision(texts: texts, buttonTitles: ["Don't Allow", "Allow"])

        // Then: not the prompt.
        #expect(decision == .notThePrompt, "\(texts)")
    }

    @Test("the words may be split across the window's title and texts")
    func wordsAcrossTexts() {
        // Given: the client in the title, the service in a body text.
        let decision = MicrophonePromptMatcher.decision(
            texts: ["SimulatorTrampoline.xpc", "would like to access the microphone."],
            buttonTitles: ["Allow"]
        )

        // Then: still the prompt.
        #expect(decision == .press(index: 0, title: "Allow"))
    }

    @Test("pgrep's output becomes process ids; junk is ignored")
    func parsesPgrep() {
        // Given / When / Then: two pids, a blank line and a word.
        #expect(MicrophonePromptMatcher.processIdentifiers(fromPgrepOutput: "412\n\n 977 \nnope\n") == [412, 977])
    }

    @Test("log text is one line and cut at the limit with an ellipsis")
    func truncates() {
        // Given / When / Then: newlines become spaces; a long text is cut; a short one is kept.
        #expect(MicrophonePromptMatcher.truncated("a\nb") == "a b")
        #expect(MicrophonePromptMatcher.truncated("abcdef", limit: 3) == "abc…")
        #expect(MicrophonePromptMatcher.truncated("abc", limit: 3) == "abc")
    }

    @Test("the clicker's last line reads pressed N, none or untrusted")
    func outcome() {
        // Given / When / Then: a press wins over trust; no press splits on trust.
        #expect(MicrophonePromptClickerOutcome(presses: 2, trusted: false).token == "pressed 2")
        #expect(MicrophonePromptClickerOutcome(presses: 0, trusted: true).token == "none")
        #expect(MicrophonePromptClickerOutcome(presses: 0, trusted: false).token == "untrusted")
    }

    @Test("the hosts read are UserNotificationCenter and CoreServicesUIAgent")
    func hosts() {
        // Given / When / Then: the prompt's observed host first, the defensive one second.
        #expect(MicrophonePromptMatcher.hostBundleIdentifiers == [
            "com.apple.UserNotificationCenter", "com.apple.coreservices.uiagent"
        ])
        #expect(MicrophonePromptMatcher.hostProcessNames == ["UserNotificationCenter", "CoreServicesUIAgent"])
    }
}
