//
//  TestSession.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A test session: the passes one mise test task runs, grouped under one id so the records they write
//  (`build/TestRun-<label>.json`) can be told from a previous task's. `armador test-session start` writes
//  `build/TestSession.json`; every `armador test` stamps the id into its record.
//
//  THE ID RULES (``resolve(environment:stored:freshID:)``):
//  1. On GitHub Actions (`GITHUB_RUN_ID` set) the id is `<GITHUB_RUN_ID>-<GITHUB_RUN_ATTEMPT>-<GITHUB_JOB>`,
//     whatever the file says. The self-hosted runner shares one `build/` between jobs, so a file or a record
//     left by an earlier job must never carry the id of this one.
//  2. Otherwise the id in `build/TestSession.json`, when the file is there and readable.
//  3. Otherwise a fresh id for this run alone.
//
//  Pure: the environment and the stored file are injected. The files are read and written by
//  ``TestSessionStore``.
//

import Foundation

public struct TestSession: Sendable, Equatable, Codable {
    /// Which rule gave the id.
    public enum Source: String, Sendable, Equatable {
        /// The GitHub Actions run, attempt and job.
        case ci
        /// `build/TestSession.json`.
        case file
        /// Neither — a fresh id for this run alone.
        case fresh

        /// Where the id came from, as the `▶ session:` line says it.
        public var summary: String {
            switch self {
            case .ci:
                "the GitHub Actions run, attempt and job"
            case .file:
                "build/TestSession.json"
            case .fresh:
                "no build/TestSession.json, so this run alone"
            }
        }
    }

    /// An id and the rule that gave it.
    public struct Resolution: Sendable, Equatable {
        public let id: String
        public let source: Source
    }

    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let id: String
    public let startedAt: Date

    public init(id: String, startedAt: Date) {
        schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.startedAt = startedAt
    }

    /// `<GITHUB_RUN_ID>-<GITHUB_RUN_ATTEMPT>-<GITHUB_JOB>`, or `nil` off GitHub Actions.
    public static func ciID(environment: [String: String]) -> String? {
        guard let ci = TestRunRecord.CIRun(environment: environment) else {
            return nil
        }
        return [ci.runID, ci.runAttempt ?? "", ci.job ?? ""].joined(separator: "-")
    }

    /// The session id a run records — the CI id, else the stored file's, else `freshID`.
    public static func resolve(environment: [String: String], stored: TestSession?, freshID: String) -> Resolution {
        if let id = ciID(environment: environment) {
            return Resolution(id: id, source: .ci)
        }
        if let stored, !stored.id.isEmpty {
            return Resolution(id: stored.id, source: .file)
        }
        return Resolution(id: freshID, source: .fresh)
    }
}
