//
//  TestLaneTiming.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The timing line `armador test` prints after every run: the tests' time against the whole
/// invocation's, and the difference.
///
/// The test time is the `.xcresult`'s testing sections, build excluded (``XcresultTestSpan``), else
/// xcsift's `test_time`, named as the source. The difference is not clamped: xcsift's summed time can
/// exceed the wall when bundles ran concurrently, and a negative says so. A measurement for a reader,
/// never a gate — no baseline, no threshold (`specs/build-and-commands.md` § *After every run: the
/// timing line, the near-allowance warning, the run summary*).
public struct TestLaneTiming: Sendable, Equatable {
    /// Where the test time came from.
    public enum Source: String, Sendable, Equatable, Codable {
        /// The `.xcresult`'s testing sections — the primary source.
        case xcresult
        /// xcsift's `summary.test_time` — the fallback when the bundle gave nothing.
        case xcsift
    }

    /// The `--label` of the run; empty for the unlabelled full-workspace run.
    public let label: String
    /// The platform argument, as typed (`ios`, `macos`, `visionos`).
    public let platform: String
    /// The tests' duration in seconds, or `nil` when no source reported one.
    public let testTime: TimeInterval?
    /// Which source ``testTime`` came from; `nil` exactly when ``testTime`` is.
    public let testTimeSource: Source?
    /// The whole invocation's wall time in seconds.
    public let wallTime: TimeInterval

    /// `wall − tests`, or `nil` when the test time is unknown.
    public var outsideTests: TimeInterval? {
        testTime.map { wallTime - $0 }
    }

    /// The label as the line names it — the unlabelled run is `(unlabelled)`, never an empty field.
    public var laneName: String {
        label.isEmpty ? "(unlabelled)" : label
    }

    /// The figures alone: `tests 18.3 s · wall 312.4 s · outside tests 294.1 s`. A time from the
    /// fallback source says so (`tests 18.3 s (xcsift test_time)`); the primary source is unmarked.
    public var figures: String {
        let tests = switch (testTime, testTimeSource) {
        case let (seconds?, .xcsift):
            "\(Self.secondsText(seconds)) s (xcsift test_time)"
        case let (seconds?, _):
            "\(Self.secondsText(seconds)) s"
        case (nil, _):
            "n/a (no .xcresult test time, and xcsift reported no test_time)"
        }
        let outside = outsideTests.map { "\(Self.secondsText($0)) s" } ?? "n/a"
        return "tests \(tests) · wall \(Self.secondsText(wallTime)) s · outside tests \(outside)"
    }

    /// The printed line, after the `⏱ timing: ` prefix:
    /// `Unit-macOS · macos · tests 18.3 s · wall 312.4 s · outside tests 294.1 s`.
    public var line: String {
        "\(laneName) · \(platform) · \(figures)"
    }

    /// A timing whose test time is already chosen. `testTimeSource` is ignored (stored as `nil`) when
    /// `testTime` is `nil`.
    public init(label: String,
                platform: String,
                testTime: TimeInterval?,
                testTimeSource: Source = .xcresult,
                wallTime: TimeInterval) {
        self.label = label
        self.platform = platform
        self.testTime = testTime
        self.testTimeSource = testTime == nil ? nil : testTimeSource
        self.wallTime = wallTime
    }

    /// A timing that picks its test time from the two sources in order: the `.xcresult`'s, then
    /// xcsift's, then none.
    public init(label: String,
                platform: String,
                xcresultTestTime: TimeInterval?,
                xcsiftTestTime: TimeInterval?,
                wallTime: TimeInterval) {
        let chosen: (seconds: TimeInterval?, source: Source) = xcresultTestTime.map { ($0, .xcresult) }
            ?? (xcsiftTestTime, .xcsift)
        self.init(label: label,
                  platform: platform,
                  testTime: chosen.seconds,
                  testTimeSource: chosen.source,
                  wallTime: wallTime)
    }

    /// One decimal, always: `18.3`, `312.0`, `-4.2`.
    static func secondsText(_ seconds: TimeInterval) -> String {
        String(format: "%.1f", seconds)
    }
}
