//
//  InactivityWatchdogState.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The state machine behind ``InactivityWatchdogPlan`` (TC-71): what has been seen, when it was last
//  seen, and — given a clock — whether the run has now been silent too long. Pure, so the decision
//  that kills a CI lane is unit-tested against real captured log lines instead of against a timer.
//
//  The command layer feeds it every chunk the `xcodebuild | tee` pipeline emits and asks for a verdict
//  on a poll. It never touches a process; see `TestWatchdog` in the `armador` target for that half.
//

import Foundation

/// Tracks output activity for one `armador test` invocation and renders the kill decision.
public struct InactivityWatchdogState: Sendable, Equatable {
    /// What the watchdog thinks right now.
    public enum Verdict: Sendable, Equatable {
        /// Output is flowing, or the tripped arm is disabled — let the run continue.
        case running
        /// No output for `seconds` while in `phase`; `lastLine` is the last thing xcodebuild said.
        case silent(phase: InactivityWatchdogPlan.Phase, seconds: Int, lastLine: String)
        /// The optional `TEST_WALL_TIMEOUT` cap was reached after `seconds`.
        case wallExceeded(seconds: Int)

        /// Whether this verdict means the run must be killed.
        public var isFatal: Bool {
            self != .running
        }

        /// The one unmistakable stderr line the watchdog prints before it kills anything.
        ///
        /// It names the cause in the words a triage needs — *host failure, not a test failure* — so a
        /// red lane is classified from its last line without opening the `.xcresult`. `nil` for
        /// ``running``.
        public var failureLine: String? {
            switch self {
            case .running:
                nil
            case let .silent(_, seconds, lastLine):
                "❌ xcodebuild silent for \(seconds) s after \"\(lastLine)\" — killed; "
                    + "host failure, not a test failure"
            case let .wallExceeded(seconds):
                "❌ xcodebuild exceeded the \(InactivityWatchdogPlan.wallTimeoutVariable) wall cap "
                    + "after \(seconds) s — killed; host failure, not a test failure"
            }
        }
    }

    /// How much of the last output line the failure line quotes before it is elided with `…`.
    public static let lastLineLimit = 120

    /// Stand-in when the run went silent before xcodebuild said anything at all.
    public static let noOutputPlaceholder = "(no output)"

    /// Which half of the invocation the stream is in. One-way: it never returns to `building`.
    public private(set) var phase: InactivityWatchdogPlan.Phase = .building

    /// The last non-empty line seen, whitespace-collapsed and truncated to ``lastLineLimit``.
    public private(set) var lastLine: String = InactivityWatchdogState.noOutputPlaceholder

    /// When output was last seen. Seeded with the run's start so a run that never prints is still
    /// bounded.
    public private(set) var lastActivity: Date

    /// When the invocation started, for the wall cap.
    public let startedAt: Date

    private let plan: InactivityWatchdogPlan

    /// - Parameters:
    ///   - plan: the thresholds this run is bounded by.
    ///   - startedAt: the moment xcodebuild was spawned.
    public init(plan: InactivityWatchdogPlan, startedAt: Date) {
        self.plan = plan
        self.startedAt = startedAt
        lastActivity = startedAt
    }

    /// Collapse a log line to one quotable line: runs of whitespace become single spaces, and anything
    /// past ``lastLineLimit`` characters is elided. xcodebuild lines run to hundreds of columns (a
    /// `SwiftCompile` line names every file in the batch), and the failure line has to stay readable.
    static func condense(_ line: String) -> String {
        let collapsed = line.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard collapsed.count > lastLineLimit else {
            return collapsed
        }
        return collapsed.prefix(lastLineLimit) + "…"
    }

    /// Record a chunk of pipeline output.
    ///
    /// Whitespace-only chunks still count as activity — xcodebuild emitting blank lines is a live
    /// process — but they never overwrite ``lastLine``, so the quoted line stays informative.
    ///
    /// - Parameters:
    ///   - text: the chunk as read from the pipeline; may hold zero, one or many lines.
    ///   - date: when it was read.
    public mutating func observe(_ text: String, at date: Date) {
        guard !text.isEmpty else {
            return
        }
        lastActivity = date
        let lines = text.split(whereSeparator: \.isNewline)
        for line in lines where InactivityWatchdogPlan.leavesBuildPhase(String(line)) {
            phase = .testing
            break
        }
        if let last = lines.last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
            lastLine = Self.condense(String(last))
        }
    }

    /// The verdict as of `now`. The wall cap is checked first: when both have tripped, the run is over
    /// for the blunter of the two reasons and saying so is less misleading.
    public func verdict(now: Date) -> Verdict {
        let elapsed = now.timeIntervalSince(startedAt)
        if let wallTimeout = plan.wallTimeout, elapsed >= wallTimeout {
            return .wallExceeded(seconds: Int(elapsed.rounded()))
        }
        guard let timeout = plan.timeout(for: phase) else {
            return .running
        }
        let silence = now.timeIntervalSince(lastActivity)
        guard silence >= timeout else {
            return .running
        }
        return .silent(phase: phase, seconds: Int(silence.rounded()), lastLine: lastLine)
    }
}
