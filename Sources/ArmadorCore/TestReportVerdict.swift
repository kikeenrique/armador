//
//  TestReportVerdict.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The three verdicts the test report (``TestReport``) shows, per run and overall: ✅ passed, ⚠️ green
//  with a finding (a flaky test), ❌ failed. Ordered, so the overall verdict is the
//  worst of its parts. Pure.
//

public enum TestReportVerdict: Int, Sendable, Equatable, Comparable, CaseIterable {
    case passed
    case warning
    case failed

    /// `✅`, `⚠️`, `❌`.
    public var emoji: String {
        switch self {
        case .passed:
            "✅"
        case .warning:
            "⚠️"
        case .failed:
            "❌"
        }
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The worst of `verdicts`; ``passed`` for none.
    public static func combined(_ verdicts: [Self]) -> Self {
        verdicts.max() ?? .passed
    }

    /// One run's verdict: a red exit is ❌, a green run with a flaky test is ⚠️, any other ✅.
    public static func run(_ record: TestRunRecord) -> Self {
        if record.status == .failed {
            return .failed
        }
        return TestReport.flakyCount(record) > 0 ? .warning : .passed
    }
}
