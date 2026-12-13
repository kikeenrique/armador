//
//  CrashDigest.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `armador crashes` reports: the app's crashes in the window grouped by process and signature,
/// and, when asked, the crashes of other processes that ran inside a simulator, the services that die
/// when a simulator shuts down (`reference/commands.md`).
public struct CrashDigest: Sendable, Equatable, Encodable {
    /// The app as the report names it: its bundle identifiers and process names.
    public let app: String
    /// The window's start.
    public let since: Date
    /// The `--since` value.
    public let window: String
    /// The app's crash groups, the most crashes first.
    public let appCrashes: [CrashGroup]
    /// Other processes' crash groups inside a simulator; nil when not asked for.
    public let simulatorServices: [CrashGroup]?
    // swiftlint:disable:previous discouraged_optional_collection - encoded report: nil (not asked for) is not empty (none found)
    /// The `.ips` reports read in the window.
    public let reportsRead: Int
    /// The `.ips` files that were not a readable report.
    public let unreadable: Int
    /// The older `.crash` text reports, counted, not read.
    public let notRead: Int

    /// The number of the app's crashes in the window.
    public var appCrashCount: Int {
        appCrashes.map(\.count).reduce(0, +)
    }

    /// The digest of `reports` (already in the window) for the app named by `bundleIdentifiers` and
    /// `processes`.
    public init(reports: [CrashReport],
                bundleIdentifiers: [String],
                processes: [String],
                window: CrashWindow,
                since: Date,
                includeSimulatorServices: Bool,
                frameLimit: Int,
                unreadable: Int,
                notRead: Int) {
        let isApp: (CrashReport) -> Bool = { report in
            processes.contains(report.process) || report.bundleIdentifier.map(bundleIdentifiers.contains) == true
        }
        app = (bundleIdentifiers + processes).joined(separator: ", ")
        self.since = since
        self.window = window.text
        appCrashes = Self.groups(reports.filter(isApp), frameLimit: frameLimit)
        simulatorServices = includeSimulatorServices
            ? Self.groups(reports.filter { !isApp($0) && $0.location.isSimulator }, frameLimit: frameLimit)
            : nil
        reportsRead = reports.count
        self.unreadable = unreadable
        self.notRead = notRead
    }

    /// The groups of `reports` by process and signature, the most crashes first, then by process name.
    private static func groups(_ reports: [CrashReport], frameLimit: Int) -> [CrashGroup] {
        Dictionary(grouping: reports) { "\($0.process)\u{0}\($0.signature)" }
            .values
            .map { CrashGroup(reports: $0, frameLimit: frameLimit) }
            .sorted { ($0.count, $1.process, $1.signature) > ($1.count, $0.process, $0.signature) }
    }

    /// One group's lines: the heading, where and on which OS it ran, the path, and the frames.
    private static func lines(of group: CrashGroup, mark: String, time: DateFormatter) -> [String] {
        let span = group.count == 1
            ? time.string(from: group.last)
            : "\(time.string(from: group.first)) → \(time.string(from: group.last))"
        var lines = [
            "\(mark) \(group.process) — \(group.signature) ×\(group.count), \(span)",
            "    ran on: \(group.ranOn.joined(separator: ", ")); OS: \(group.osVersions.joined(separator: ", "))",
            "    path: \(group.path)"
        ]
        lines += group.frames.enumerated().map { "    \($0.offset) \($0.element)" }
        return lines
    }

    /// The `yyyy-MM-dd HH:mm` formatter in `timeZone`.
    private static func formatter(timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }

    /// The human report, one line each, times in `timeZone`.
    public func lines(timeZone: TimeZone = .current) -> [String] {
        let time = Self.formatter(timeZone: timeZone)
        var lines = ["▶ crashes: \(app) since \(time.string(from: since)) (\(window))"]
        if appCrashes.isEmpty {
            lines.append("✓ no crash of \(app) since \(time.string(from: since))")
        }
        lines += appCrashes.flatMap { Self.lines(of: $0, mark: "✗", time: time) }
        if let simulatorServices {
            lines.append(simulatorServices.isEmpty
                ? "✓ no crash of another process inside a simulator since \(time.string(from: since))"
                : "▶ other processes inside a simulator:")
            lines += simulatorServices.flatMap { Self.lines(of: $0, mark: "·", time: time) }
        }
        var totals = "totals: \(appCrashCount) crash(es) of the app in \(appCrashes.count) group(s)"
        if let simulatorServices {
            totals += ", \(simulatorServices.map(\.count).reduce(0, +)) of other simulator processes"
        }
        totals += "; \(reportsRead) report(s) in the window, \(unreadable) unreadable, \(notRead) .crash not read"
        lines.append(totals)
        return lines
    }

    /// The JSON report, sorted keys, ISO 8601 dates. No trailing newline.
    public func jsonReport() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        // JSONEncoder emits UTF-8, so the `{}` fallback is unreachable.
        return try String(bytes: encoder.encode(self), encoding: .utf8) ?? "{}"
    }
}
