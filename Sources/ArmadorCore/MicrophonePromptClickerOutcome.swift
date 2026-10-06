//
//  MicrophonePromptClickerOutcome.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// How a run of `armador sim-answer-microphone-prompt` ended, printed as its last line
/// (`clicker: <token>`) so a CI step can put it on one summary line without parsing the whole log.
public enum MicrophonePromptClickerOutcome: Equatable, Sendable {
    /// It pressed the prompt's button this many times (a dry run counts the presses it would have made).
    case pressed(count: Int)
    /// It pressed nothing, with Accessibility permission.
    case none
    /// It pressed nothing and this process was never a trusted Accessibility client.
    case untrusted

    /// The token after `clicker:` — `pressed N`, `none` or `untrusted`.
    public var token: String {
        switch self {
        case let .pressed(count):
            "pressed \(count)"
        case .none:
            "none"
        case .untrusted:
            "untrusted"
        }
    }

    /// Decide from the presses made and whether the process was trusted at the end.
    public init(presses: Int, trusted: Bool) {
        if presses > 0 {
            self = .pressed(count: presses)
        } else {
            self = trusted ? .none : .untrusted
        }
    }
}
