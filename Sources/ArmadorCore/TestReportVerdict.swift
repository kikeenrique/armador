//
//  TestReportVerdict.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The three verdicts the test report (``TestReport``) shows, per run and overall: ✅ passed, ⚠️ green
//  with a finding (a flaky test, an inconclusive pass), ❌ failed. Ordered, so the overall verdict is the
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

    /// One run's verdict. A pass verdict the task noted for the run's label wins over the exit code —
    /// it is the task's own decision (``TestSessionPass``): `failed` is ❌, `inconclusive` is ⚠️. Without
    /// one, or with a `passed` note, a red exit is ❌ and a green run with a flaky test is ⚠️.
    public static func run(_ record: TestRunRecord, note: TestSessionPass?) -> Self {
        switch note?.verdict {
        case .failed:
            return .failed
        case .inconclusive:
            return .warning
        case .passed:
            return TestReport.flakyCount(record) > 0 ? .warning : .passed
        case nil:
            if record.status == .failed {
                return .failed
            }
            return TestReport.flakyCount(record) > 0 ? .warning : .passed
        }
    }

    /// A noted pass on its own: `passed` ✅, `failed` ❌, `inconclusive` ⚠️.
    public static func pass(_ pass: TestSessionPass) -> Self {
        switch pass.verdict {
        case .passed:
            .passed
        case .failed:
            .failed
        case .inconclusive:
            .warning
        }
    }
}
