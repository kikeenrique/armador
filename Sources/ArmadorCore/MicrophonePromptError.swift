//
//  MicrophonePromptError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Why `armador sim-answer-microphone-prompt` stopped before watching.
public enum MicrophonePromptError: Error, CustomStringConvertible, Equatable, Sendable {
    /// The command only exists for macOS hosts: the prompt and the Accessibility API are macOS's.
    case unsupportedHost
    /// `--timeout` must be a positive number of seconds.
    case invalidTimeout(Int)

    public var description: String {
        switch self {
        case .unsupportedHost:
            """
            sim-answer-microphone-prompt only works on a Mac: the prompt it answers and the Accessibility API it \
            uses exist only there.
            """
        case let .invalidTimeout(seconds):
            "--timeout must be a positive number of seconds, not \(seconds)."
        }
    }
}
