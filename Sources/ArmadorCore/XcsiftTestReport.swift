//
//  XcsiftTestReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The part of xcsift's `-f json` document that `armador test`'s run summary reads (TC-75): the pass
//  and fail counts, `test_time`, `failed_tests`, `flaky_tests` and `slow_tests`. Decoded from the
//  SECOND, internal xcsift pass over the saved raw log — the first pass, the TOON one the lane log
//  shows, is unchanged.
//
//  What xcsift 1.5.0 actually emits, measured 2026-09-25 over this repo's saved logs:
//  - `slow_tests[]{test,duration}` is the ONLY per-test duration a green run carries — there is no
//    all-tests table, only the tests above `--slow-threshold`. A test's name is the display name
//    (`Suite testName` for XCTest, the `@Test("…")` string for Swift Testing), with no separate suite.
//  - A test that failed and never recovered is in `failed_tests` and NOT in `slow_tests`; a test that
//    failed and then passed on retry is in `failed_tests`, `flaky_tests` AND (with its passing
//    attempt's duration) `slow_tests`.
//  - `summary.test_time` is a string (`"18.335s"`) and is ABSENT on some lanes that ran on simulator
//    clones (the iOS unit and accessibility logs carry none) — so it is optional here.
//  - `status` says `failed` for a retry-rescued run xcodebuild itself called green, and `success` for a
//    truncated log (a killed run), so the summary never takes its verdict from this field
//    (``TestLaneStatus``).
//  - With `GITHUB_ACTIONS` set, xcsift appends `::error`/`::notice` workflow-command lines AFTER the
//    JSON document, which is why ``parse(_:)`` drops those lines before decoding.
//
//  Every field is optional or defaulted: a future xcsift that drops or renames one degrades the summary
//  instead of failing the run — the summary is the index, never the evidence.
//

import Foundation

public struct XcsiftTestReport: Sendable, Equatable, Decodable {
    /// One `failed_tests[]` entry.
    public struct FailedTest: Sendable, Equatable, Decodable {
        public let test: String
        public let message: String?
        public let file: String?
        public let line: Int?
        public let duration: TimeInterval?

        public init(test: String,
                    message: String? = nil,
                    file: String? = nil,
                    line: Int? = nil,
                    duration: TimeInterval? = nil) {
            self.test = test
            self.message = message
            self.file = file
            self.line = line
            self.duration = duration
        }
    }

    /// One `slow_tests[]` entry — a test name and its duration in seconds.
    public struct TimedTest: Sendable, Equatable, Decodable {
        public let test: String
        public let duration: TimeInterval

        public init(test: String, duration: TimeInterval) {
            self.test = test
            self.duration = duration
        }
    }

    /// The `summary` object's counters this report reads (snake-case keys, converted by the decoder).
    struct Counters: Sendable, Equatable, Decodable {
        let passedTests: Int?
        let failedTests: Int?
        let testTime: String?
    }

    /// The top-level keys, camel-cased by ``parse(_:)``'s `.convertFromSnakeCase` strategy.
    enum CodingKeys: String, CodingKey {
        case summary
        case failedTests
        case flakyTests
        case slowTests
    }

    public let passedCount: Int
    public let failedCount: Int
    /// `summary.test_time` in seconds, or `nil` when xcsift reported none.
    public let testTime: TimeInterval?
    public let failedTests: [FailedTest]
    public let flakyTests: [String]
    public let slowTests: [TimedTest]

    public init(passedCount: Int = 0,
                failedCount: Int = 0,
                testTime: TimeInterval? = nil,
                failedTests: [FailedTest] = [],
                flakyTests: [String] = [],
                slowTests: [TimedTest] = []) {
        self.passedCount = passedCount
        self.failedCount = failedCount
        self.testTime = testTime
        self.failedTests = failedTests
        self.flakyTests = flakyTests
        self.slowTests = slowTests
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let counters = try container.decodeIfPresent(Counters.self, forKey: .summary)
        try self.init(passedCount: counters?.passedTests ?? 0,
                      failedCount: counters?.failedTests ?? 0,
                      testTime: counters?.testTime.flatMap(Self.seconds(fromTestTime:)),
                      failedTests: container.decodeIfPresent([FailedTest].self, forKey: .failedTests) ?? [],
                      flakyTests: container.decodeIfPresent([String].self, forKey: .flakyTests) ?? [],
                      slowTests: container.decodeIfPresent([TimedTest].self, forKey: .slowTests) ?? [])
    }

    /// Decodes xcsift's `-f json` output, or `nil` when it is not a readable document (an empty log
    /// makes xcsift print a usage error instead). Lines starting with `::` — the GitHub workflow
    /// commands xcsift appends when `GITHUB_ACTIONS` is set — are dropped first.
    public static func parse(_ output: String) -> XcsiftTestReport? {
        let document = output
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.hasPrefix("::") }
            .joined(separator: "\n")
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try? decoder.decode(XcsiftTestReport.self, from: Data(document.utf8))
    }

    /// `"18.335s"` → `18.335`; a bare number is accepted too, anything else is `nil`.
    static func seconds(fromTestTime text: String) -> TimeInterval? {
        let trimmed = text.hasSuffix("s") ? String(text.dropLast()) : text
        return TimeInterval(trimmed)
    }
}
