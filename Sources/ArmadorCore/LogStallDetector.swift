//
//  LogStallDetector.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Decides when `armador test`'s raw xcodebuild log has gone silent long enough to alert, and when it
/// has spoken again — the stall alert of `specs/testing-strategy.md` § *CI time budget*.
///
/// It only reports: nothing it says ends a process. Times are offsets from the start of the watch, so a
/// test drives it with plain durations and no clock. One stall alerts once; the next line re-arms it, and
/// that line reports the recovery.
public struct LogStallDetector: Sendable, Equatable {
    /// What one observation found.
    public enum Event: Sendable, Equatable {
        /// The log has had no new line for `silence`, at least the threshold; `lastLine` is the last line
        /// seen, or `nil` when the run has written none.
        case stalled(silence: Duration, lastLine: String?)
        /// A line arrived after a stall, ending `silence`.
        case resumed(silence: Duration)
    }

    /// The silence that alerts: a fixed bound, not a lane option, because it sits far above any healthy
    /// gap between two log lines (a test's own allowance is at most 300 s) and the alert ends nothing.
    public static let threshold: Duration = .seconds(10 * 60)

    /// The silence that alerts this detector.
    public let threshold: Duration
    /// When the last line arrived — or the watch started, before the first.
    public private(set) var lastActivity: Duration
    /// The last line seen, or `nil` before the first.
    public private(set) var lastLine: String?
    /// Whether the current silence has already alerted.
    public private(set) var isStalled = false
    /// The log's size at the last observation; a different size is new output.
    private var logSize: UInt64 = 0

    public init(threshold: Duration = Self.threshold, startedAt: Duration = .zero) {
        self.threshold = threshold
        lastActivity = startedAt
    }

    /// Records a line arriving at `time`; `line` is its text, or `nil` when the output carried no
    /// readable line, which keeps the last one. Reports the recovery when the log was stalled.
    public mutating func lineArrived(_ line: String?, at time: Duration) -> Event? {
        let silence = time - lastActivity
        lastActivity = time
        if let line {
            lastLine = line
        }
        guard isStalled else {
            return nil
        }
        isStalled = false
        return .resumed(silence: silence)
    }

    /// Reports the stall once when the silence at `time` has reached the threshold.
    public mutating func check(at time: Duration) -> Event? {
        let silence = time - lastActivity
        guard !isStalled, silence >= threshold else {
            return nil
        }
        isStalled = true
        return .stalled(silence: silence, lastLine: lastLine)
    }

    /// One poll of the log file: a size other than the last one is new output, whose last line is read
    /// from `tail` (the file's last bytes); an unchanged size is silence, checked against the threshold.
    public mutating func observe(logSize size: UInt64, tail: Data, at time: Duration) -> Event? {
        guard size != logSize else {
            return check(at: time)
        }
        logSize = size
        return lineArrived(Self.lastLine(inTail: tail), at: time)
    }
}
