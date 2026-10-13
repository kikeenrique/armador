//
//  TestReport+Text.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The test report's text forms: run times as `m:ss` / `h:mm:ss`, a test's duration in seconds, UTC
//  timestamps, and the escaping that keeps a test name or a failure message from breaking a table, a
//  code span or the `<details>` HTML around it. Pure.
//

import Foundation

extension TestReport {
    /// `0:07`, `12:34`, `1:02:03` — whole seconds, rounded; a negative time reads `0:00`.
    public static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = total % 3600 / 60
        let rest = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%d:%02d", minutes, rest)
    }

    /// One test's duration: `12.3 s`, `< 0.1 s`.
    static func testSeconds(_ seconds: Double) -> String {
        seconds < 0.1 ? "< 0.1 s" : "\(TestLaneTiming.secondsText(seconds)) s"
    }

    /// `2026-09-28 12:34 UTC`, or with seconds `2026-09-28 12:34:56 UTC`.
    static func utc(_ date: Date, seconds: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = seconds ? "yyyy-MM-dd HH:mm:ss" : "yyyy-MM-dd HH:mm"
        return formatter.string(from: date) + " UTC"
    }

    /// `1 run record`, `3 run records`; `pluralNoun` for a noun that does not take an `s`.
    static func plural(_ count: Int, _ noun: String, _ pluralNoun: String? = nil) -> String {
        "\(count) \(count == 1 ? noun : pluralNoun ?? noun + "s")"
    }

    /// The label as the report names it — the unlabelled run is `(unlabelled)`.
    static func runName(_ record: TestRunRecord) -> String {
        record.label.isEmpty ? "(unlabelled)" : record.label
    }

    /// Prose from the records: line breaks flattened, and `<` `>` `&` escaped so the text cannot open or
    /// close an HTML tag inside `<details>`. Cut to `limit` characters with `…` when given.
    static func prose(_ text: String, limit: Int? = nil) -> String {
        var flat = text.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        if let limit, flat.count > limit {
            flat = String(flat.prefix(limit)) + "…"
        }
        return flat.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    /// A code span: backticks inside become `'`, line breaks are flattened.
    static func code(_ text: String) -> String {
        let flat = text.replacingOccurrences(of: "`", with: "'")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
        return "`\(flat)`"
    }

    /// A table cell: pipes escaped on top of ``prose(_:limit:)``.
    static func cell(_ text: String) -> String {
        prose(text).replacingOccurrences(of: "|", with: "\\|")
    }

    /// `file:line`, `file`, or `nil` without a file.
    static func location(file: String?, line: Int?) -> String? {
        guard let file, !file.isEmpty else {
            return nil
        }
        return line.map { "\(file):\($0)" } ?? file
    }
}
