//
//  TestReportScope.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Which run records the test report covers: one session's (the current one by default, resolved by
//  ``TestSession``'s rules, or one named with `--session`) or every record in `build/` (`--all`). A
//  record left in `build/` by an earlier task carries another session's id and is excluded. Pure.
//

import Foundation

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

    /// The noted passes of the sessions the selected records belong to — the one session's, or, for
    /// ``all``, those of every session a selected record carries.
    public func passes(_ passes: TestSessionPasses, records: [TestRunRecord]) -> [TestSessionPass] {
        switch self {
        case let .session(id):
            return passes.passes(session: id)
        case .all:
            var seen: Set<String> = []
            let sessions = records.map(\.sessionID).filter { seen.insert($0).inserted }
            return sessions.flatMap { passes.passes(session: $0) }
        }
    }
}
