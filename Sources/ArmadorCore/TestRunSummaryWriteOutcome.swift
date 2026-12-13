//
//  TestRunSummaryWriteOutcome.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What ``TestRunSummaryWriter`` did with one destination, and the status line that says so. A
/// failure is a warning, never an exit code: the summary is a convenience, not a gate.
public struct TestRunSummaryWriteOutcome: Sendable, Equatable {
    /// Which of ``TestRunSummaryDestinations``' files this is about.
    public enum Destination: Sendable, Equatable {
        case record
        case summary
        case stepSummary
    }

    /// What happened to it.
    public enum Result: Sendable, Equatable {
        /// Replaced (`build/` files) or appended whole (the step summary).
        case written
        /// Appended, cut to fit GitHub's per-step limit (``StepSummarySection``).
        case truncated
        /// Not written; the reason.
        case failed(String)
    }

    public let destination: Destination
    public let url: URL
    public let result: Result

    /// Whether the line is a warning.
    public var isFailure: Bool {
        if case .failed = result {
            return true
        }
        return false
    }

    /// The status line: `▶ record: <path>`, `▶ summary: <path>`,
    /// `▶ summary: appended to GITHUB_STEP_SUMMARY`, or a `⚠︎ test summary:` warning.
    public var line: String {
        if case let .failed(reason) = result {
            let verb = destination == .stepSummary ? "append to" : "write"
            return "⚠︎ test summary: could not \(verb) \(url.path): \(reason)"
        }
        switch destination {
        case .record:
            return "▶ record: \(url.path)"
        case .summary:
            return "▶ summary: \(url.path)"
        case .stepSummary:
            let appended = "▶ summary: appended to \(TestRunSummaryDestinations.stepSummaryVariable)"
            return result == .truncated ? appended + ", truncated to GitHub's 1 MiB step limit" : appended
        }
    }

    public init(destination: Destination, url: URL, result: Result) {
        self.destination = destination
        self.url = url
        self.result = result
    }
}
