//
//  MacUITestPreflightVerdict.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The answer of ``MacUITestPreflight/verdict(for:startsRun:)``: whether a macOS UI-test run may start, with the
/// one line armador prints either way.
public enum MacUITestPreflightVerdict: Equatable, Sendable {
    /// Every condition is met.
    case ready(String)
    /// A condition could not be read; the run goes on rather than fail on a missing value.
    case readyWithWarning(String)
    /// A condition fails: the run stops before anything is built or run.
    case blocked(String)

    /// The line armador prints.
    public var line: String {
        switch self {
        case let .ready(line),
             let .readyWithWarning(line),
             let .blocked(line):
            line
        }
    }

    /// Whether the run may start.
    public var proceeds: Bool {
        switch self {
        case .ready,
             .readyWithWarning:
            true
        case .blocked:
            false
        }
    }

    /// Whether the line is printed as a warning.
    public var isWarning: Bool {
        if case .readyWithWarning = self {
            return true
        }
        return false
    }
}
