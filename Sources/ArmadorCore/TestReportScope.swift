//
//  TestReportScope.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which run records the test report covers: one session's (``TestSession``'s current one, or
/// `--session`), or every record in `build/` (`--all`). A record an earlier task left behind carries
/// another session's id, so a session scope excludes it.
public enum TestReportScope: Sendable, Equatable {
    /// The records whose `sessionID` is this one.
    case session(String)
    /// Every record.
    case all

    /// `session <id>`, `every record`.
    public var summary: String {
        switch self {
        case let .session(id):
            "session \(id)"
        case .all:
            "every record"
        }
    }

    /// The records in scope. A passing build-for-testing run is never in scope: it ran no test, and
    /// would read as a run of 0 tests. A failed one is, so the report says why no test ran.
    public func records(_ records: [TestRunRecord]) -> [TestRunRecord] {
        let reported = records.filter { !$0.isBuildOnly || $0.status != .success }
        return switch self {
        case let .session(id):
            reported.filter { $0.sessionID == id }
        case .all:
            reported
        }
    }
}
