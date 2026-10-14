//
//  XcsiftTestReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The part of xcsift's `-f json` document that `armador test`'s run summary reads (TC-75): the pass
//  and fail counts, `test_time`, `failed_tests`, `flaky_tests`, `slow_tests` and the build `errors`. Decoded from the
//  SECOND, internal xcsift pass over the saved raw log — the first pass, the TOON one the lane log
//  shows, is unchanged.
//
//  What xcsift 1.5.0 actually emits, measured 2026-09-25 over this repo's saved logs, re-checked on
//  1.6.0 (2026-10-14: 1.5.0 and 1.6.0 run side by side over the same seven saved lane logs and the same
//  hand-written excerpts — every point below came out identical on both):
//  - `slow_tests[]{test,duration}` is the ONLY per-test duration a green run carries — there is no
//    all-tests table, only the tests above `--slow-threshold`. A test's name is the display name
//    (`Suite testName` for XCTest, the `@Test("…")` string for Swift Testing), with no separate suite —
//    except on a parallel-worker lane, whose `Test case '…' passed on '…'` lines give xcodebuild's
//    `Suite/method()` instead (both versions).
//  - A test that failed and never recovered is in `failed_tests` and NOT in `slow_tests`; a test that
//    failed and then passed on retry is in `failed_tests`, `flaky_tests` AND (with its passing
//    attempt's duration) `slow_tests`.
//  - `summary.test_time` is a string (`"18.335s"`) and is ABSENT on a lane whose log has no serial
//    run-total line (`Executed N tests…`, `Test run with N tests…`) — the parallel-worker lanes: the iOS
//    and visionOS unit lanes on simulator clones, and the macOS unit lane too — so it is optional here.
//    (The accessibility lane now runs direct on the device and its log carries one.)
//  - `status` says `failed` for a retry-rescued run xcodebuild itself called green, and `success` for a
//    log cut short mid-test (a killed run; a log cut during the BUILD reads `incomplete`), so the
//    summary never takes its verdict from this field (``TestLaneStatus``).
//  - A build that fails to compile carries `errors[]{file,message,line}` (measured 2026-09-26 on a raw
//  xcodebuild excerpt with two `file.swift:L:C: error:` lines and `** TEST FAILED **`, re-checked on
//  1.6.0): `file` is the absolute path, the column is dropped, and warnings are counted but not listed
//  (the pass has no `-w`). An error with no source location keeps the TOOL's name in `file`
//  (`xcodebuild`, `clang`) and has no `line` — so both are optional here.
//  - With `GITHUB_ACTIONS` set, xcsift appends `::error`/`::notice` workflow-command lines AFTER the
//    JSON document, which is why ``parse(_:)`` drops those lines before decoding.
//
//  What 1.6.0 changed for this document (both measured only on hand-written excerpts — no saved lane
//  log has a skipped test or a red Swift Testing run): a skipped Swift Testing test is no longer
//  counted in `passed_tests` (1.5.0 did), and a red run no longer reports the last Swift Testing test
//  to start, unquoted `name()` form, as "Test did not complete" when it passed.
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

    /// One `errors[]` entry — a compiler or build-system error. `file` is a path for a compiler error
    /// and the tool's name (`xcodebuild`, `clang`) for one with no source location, which has no `line`.
    public struct BuildError: Sendable, Equatable, Decodable {
        public let message: String?
        public let file: String?
        public let line: Int?

        public init(message: String? = nil, file: String? = nil, line: Int? = nil) {
            self.message = message
            self.file = file
            self.line = line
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
        case errors
    }

    public let passedCount: Int
    public let failedCount: Int
    /// `summary.test_time` in seconds, or `nil` when xcsift reported none.
    public let testTime: TimeInterval?
    public let failedTests: [FailedTest]
    public let flakyTests: [String]
    public let slowTests: [TimedTest]
    /// The build's errors — non-empty when the run failed before (or instead of) running tests.
    public let buildErrors: [BuildError]

    public init(passedCount: Int = 0,
                failedCount: Int = 0,
                testTime: TimeInterval? = nil,
                failedTests: [FailedTest] = [],
                flakyTests: [String] = [],
                slowTests: [TimedTest] = [],
                buildErrors: [BuildError] = []) {
        self.passedCount = passedCount
        self.failedCount = failedCount
        self.testTime = testTime
        self.failedTests = failedTests
        self.flakyTests = flakyTests
        self.slowTests = slowTests
        self.buildErrors = buildErrors
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let counters = try container.decodeIfPresent(Counters.self, forKey: .summary)
        try self.init(passedCount: counters?.passedTests ?? 0,
                      failedCount: counters?.failedTests ?? 0,
                      testTime: counters?.testTime.flatMap(Self.seconds(fromTestTime:)),
                      failedTests: container.decodeIfPresent([FailedTest].self, forKey: .failedTests) ?? [],
                      flakyTests: container.decodeIfPresent([String].self, forKey: .flakyTests) ?? [],
                      slowTests: container.decodeIfPresent([TimedTest].self, forKey: .slowTests) ?? [],
                      buildErrors: container.decodeIfPresent([BuildError].self, forKey: .errors) ?? [])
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
