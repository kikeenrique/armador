//
//  TestReportDetail.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  How much of each run the test report (``TestReport``) shows. The report is rendered at the first level,
//  and at each next one only while it is still over the size limit (GitHub's 65,536-character comment):
//  the slowest tests go first, then the near-allowance list, then the failure lists shrink and their
//  messages are shortened, and last the per-run sections go altogether, leaving the overview. Pure.
//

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
