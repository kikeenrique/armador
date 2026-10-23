//
//  TestReportScope.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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

    /// The records in scope.
    public func records(_ records: [TestRunRecord]) -> [TestRunRecord] {
        switch self {
        case let .session(id):
            records.filter { $0.sessionID == id }
        case .all:
            records
        }
    }
}
