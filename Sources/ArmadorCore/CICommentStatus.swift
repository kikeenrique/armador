//
//  CICommentStatus.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A job's one-line status in the PR comment (``CIComment``), the line under its section heading:
//
//      ❌ **failed** · attempt 2 · tests 118 · 1 · 0 · 0 · 1 flaky · wall 21:04 · [job log](<url>)
//
//  — the verdict, the run attempt, the tests (passed · failed · skipped · expected failures, summed over
//  the job's runs), the flaky count, the job's test wall time (first run's start to last run's end) and
//  the job log. The overview table is REGENERATED from these lines on every edit, so the line is parsed
//  back (``init(line:)``) as well as rendered (``line``); the two are each other's inverse. Pure.
//

public struct CICommentStatus: Sendable, Equatable {
    public let verdict: TestReportVerdict
    public let attempt: Int
    /// `118 · 1 · 0 · 0`, or `no results`.
    public let tests: String
    public let flaky: Int
    /// `21:04`.
    public let wall: String
    public let logURL: String?

    /// The status line, as the section shows it.
    public var line: String {
        var parts = [
            "\(verdict.emoji) **\(Self.word(verdict))**",
            "attempt \(attempt)",
            "tests \(tests)",
            "\(flaky) flaky",
            "wall \(wall)"
        ]
        if let logURL {
            parts.append("[job log](\(logURL))")
        }
        return parts.joined(separator: " · ")
    }

    public init(verdict: TestReportVerdict, attempt: Int, tests: String, flaky: Int, wall: String, logURL: String?) {
        self.verdict = verdict
        self.attempt = attempt
        self.tests = tests
        self.flaky = flaky
        self.wall = wall
        self.logURL = logURL
    }

    /// The status a line states, or `nil` for a line not shaped like ``line``.
    public init?(line: String) {
        guard let verdict = TestReportVerdict.allCases.first(where: { line.hasPrefix($0.emoji + " **") }) else {
            return nil
        }
        let parts = line.components(separatedBy: " · ")
        guard let attempt = parts.first(where: { $0.hasPrefix("attempt ") }).flatMap({ Int($0.dropFirst("attempt ".count)) }),
              let testsStart = parts.firstIndex(where: { $0.hasPrefix("tests ") }),
              let flakyIndex = parts.firstIndex(where: { $0.hasSuffix(" flaky") }),
              testsStart < flakyIndex,
              let flaky = Int(parts[flakyIndex].dropLast(" flaky".count)),
              let wall = parts.first(where: { $0.hasPrefix("wall ") }) else {
            return nil
        }
        self.verdict = verdict
        self.attempt = attempt
        tests = String(parts[testsStart ..< flakyIndex].joined(separator: " · ").dropFirst("tests ".count))
        self.flaky = flaky
        self.wall = String(wall.dropFirst("wall ".count))
        let linkPrefix = "[job log]("
        logURL = parts.last
            .flatMap { $0.hasPrefix(linkPrefix) && $0.hasSuffix(")") ? String($0.dropFirst(linkPrefix.count).dropLast()) : nil }
    }

    /// `passed`, `passed with a finding`, `failed`.
    public static func word(_ verdict: TestReportVerdict) -> String {
        switch verdict {
        case .passed:
            "passed"
        case .warning:
            "passed with a finding"
        case .failed:
            "failed"
        }
    }
}
