//
//  TestLaneTiming.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The per-lane timing line `armador test` prints after every run (testing plan item 1, decided
//  2026-09-08): how long the TESTS took against how long the whole INVOCATION took, and the
//  difference, so "the tests took 70 s" and "the step took 12 min" sit on one line instead of being
//  reconstructed from a raw log.
//
//  - Test time is xcsift's `summary.test_time` over the saved log, as xcsift reports it — the sum of
//    the `Test run … passed after N seconds` lines it read. Absent on some clone-parallel lanes, and
//    then the line says so instead of inventing a number.
//  - Wall time is armador's own monotonic measurement of the whole invocation: simulator resolution,
//    the build, the tests, every retry iteration xcodebuild ran inside the same call, and the xcsift
//    post-pass.
//  - The difference is plain `wall − tests`, NOT clamped: when bundles ran concurrently their summed
//    test time can exceed the wall, and a negative difference says exactly that.
//
//  No baseline, no threshold, no verdict (owner decision — a checked-in `.xcbaseline` once made a lane
//  that caught nothing, TC-19). The line is a measurement for a reader, never a gate.
//

import Foundation

public struct TestLaneTiming: Sendable, Equatable {
    /// The `--label` of the run; empty for the unlabelled full-workspace run.
    public let label: String
    /// The platform argument, as typed (`ios`, `macos`, `visionos`).
    public let platform: String
    /// xcsift's `test_time` in seconds, or `nil` when it reported none.
    public let testTime: TimeInterval?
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

    /// The figures alone: `tests 18.3 s · wall 312.4 s · outside tests 294.1 s`.
    public var figures: String {
        let tests = testTime.map { "\(Self.secondsText($0)) s" } ?? "n/a (xcsift reported no test_time)"
        let outside = outsideTests.map { "\(Self.secondsText($0)) s" } ?? "n/a"
        return "tests \(tests) · wall \(Self.secondsText(wallTime)) s · outside tests \(outside)"
    }

    /// The printed line, after the `⏱ timing: ` prefix:
    /// `Unit-macOS · macos · tests 18.3 s · wall 312.4 s · outside tests 294.1 s`.
    public var line: String {
        "\(laneName) · \(platform) · \(figures)"
    }

    public init(label: String, platform: String, testTime: TimeInterval?, wallTime: TimeInterval) {
        self.label = label
        self.platform = platform
        self.testTime = testTime
        self.wallTime = wallTime
    }

    /// One decimal, always: `18.3`, `312.0`, `-4.2`.
    static func secondsText(_ seconds: TimeInterval) -> String {
        String(format: "%.1f", seconds)
    }
}
