//
//  TestReportDetail.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How much of each run the test report (``TestReport``) shows. The report moves to the next level only
/// while it is still over GitHub's comment limit, so the cases are in the order details are given up.
public enum TestReportDetail: Int, Sendable, Equatable, CaseIterable {
    /// Every section; each failure list capped at ``TestReport/failureLimit``.
    case full
    /// No slowest-tests list.
    case withoutSlowest
    /// No slowest-tests list and no near-allowance list.
    case withoutTimings
    /// As above, with at most 5 failures per run and each message cut to 200 characters.
    case compact
    /// The title, verdict, overview and passes only.
    case overviewOnly

    /// Whether the per-run `<details>` sections are rendered.
    public var showsRunSections: Bool {
        self != .overviewOnly
    }

    public var showsSlowest: Bool {
        self == .full
    }

    public var showsNearAllowance: Bool {
        self == .full || self == .withoutSlowest
    }

    /// At most this many failures (and build errors) listed per run.
    public var failureLimit: Int {
        self == .compact ? 5 : TestReport.failureLimit
    }

    /// Each failure message is cut to this many characters, or `nil` for no cut.
    public var messageLimit: Int? {
        self == .compact ? 200 : nil
    }
}
