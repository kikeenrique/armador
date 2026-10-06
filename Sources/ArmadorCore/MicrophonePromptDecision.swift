//
//  MicrophonePromptDecision.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// What `armador sim-answer-microphone-prompt` does about one window it read
/// (``MicrophonePromptMatcher/decision(texts:buttonTitles:)``).
public enum MicrophonePromptDecision: Equatable, Sendable {
    /// The window is not the simulator's microphone prompt: touch nothing in it.
    case notThePrompt
    /// The window is the prompt but has no button the clicker may press (no "Allow", no "OK").
    case noAcceptableButton
    /// Press the button at `index` of the titles given, titled `title`.
    case press(index: Int, title: String)
}
