//
//  XcsiftTestReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The part of xcsift's `-f json` document that `armador test`'s run summary reads, decoded from the
/// second, silent xcsift pass over the saved raw log.
///
/// What the document carries, and so what this type can rely on:
/// - `slow_tests` is the only per-test duration of a green run, and only above `--slow-threshold`. A
///   name is the display name (`Suite testName`, or the `@Test("…")` string), except on a
///   parallel-worker lane, whose lines give xcodebuild's `Suite/method()`.
/// - A test that never recovered is in `failed_tests` only; one rescued by a retry is in
///   `failed_tests`, `flaky_tests` and, with its passing duration, `slow_tests`.
/// - `summary.test_time` is a string (`"18.335s"`), absent when the log has no serial run-total line
///   (the parallel-worker lanes).
/// - `status` is not a verdict: it reads `failed` for a retry-rescued green run and `success` for a log
///   cut mid-test (``TestLaneStatus``).
/// - `errors[]` holds a failed compile's errors with an absolute `file` and no column; an error with no
///   source location has the tool's name in `file` and no `line`.
/// - With `GITHUB_ACTIONS` set, `::` workflow-command lines follow the JSON, so ``parse(_:)`` drops them.
///
/// Every field is optional or defaulted, so an xcsift that drops or renames one degrades the summary
/// instead of failing the run.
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
