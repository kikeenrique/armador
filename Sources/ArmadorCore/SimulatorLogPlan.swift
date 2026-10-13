//
//  SimulatorLogPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Derivations for `armador sim-logs` (ADR-0022): which booted device to read, what predicate to hand
//  `log show`, and where the archive lands. Pure and unit-testable — the command owns the `Process`
//  work.
//
//  TWO SOURCES, ONE SHAPE. `ios`/`visionos` read a booted simulator through `xcrun simctl spawn <udid>
//  log show`; `macos` reads THIS Mac's own unified log through `log show` directly, because the macOS
//  app is a host process and no simulator ever holds its trace. Predicate, `--subsystem`, `--since`,
//  the ndjson/syslog styles and the archive naming are identical either way — only the argv prefix and
//  the destination folder differ.
//
//  WHY `log show` AND NOT THE XCODE CONSOLE. Xcode's console is the debuggee's stdout/stderr PLUS the
//  unified log; only the latter is retrievable after the fact from outside Xcode. Anything a target
//  emits with `print()` never enters os_log and CANNOT be recovered here — code that wants to be
//  captured must use `Logger`. The app's own subsystems do; this is a real ceiling on the task, not an
//  option to flip. It applies to BOTH sources.
//
//  WHY ndjson IS THE DEFAULT STYLE. `--style syslog` renders a readable line but DISCARDS the metadata
//  that makes an archive queryable later: subsystem, category, threadID, activityIdentifier,
//  messageType, formatString, backtrace frames, bootUUID, processImagePath. ndjson carries all of it,
//  one JSON object per line, so a saved capture can be re-filtered without re-running the session.
//

import Foundation

public struct SimulatorLogPlan: Sendable {
    /// A device `simctl list devices booted` reported, with the runtime heading it was listed under.
    public struct BootedDevice: Sendable, Equatable {
        public let name: String
        public let udid: String
        /// The runtime section the device appeared in, e.g. `iOS 26.5`.
        public let runtime: String

        public init(name: String, udid: String, runtime: String) {
            self.name = name
            self.udid = udid
            self.runtime = runtime
        }
    }

    /// How `log show` renders each entry.
    public enum Style: String, Sendable, CaseIterable {
        /// One JSON object per line, carrying the full metadata record. The archive default.
        case ndjson
        /// The human-readable one-line rendering. Metadata-lossy — for eyeballing, not archiving.
        case syslog
    }

    /// Which unified log the trace is read from.
    public enum Source: Sendable, CaseIterable {
        /// A booted simulator, read through `xcrun simctl spawn <udid> log show`.
        case simulator
        /// This Mac's own unified log, read through `log show` — where the macOS app's trace lives.
        case host

        /// Archives live under the project's own `tmp/` (never the system temp dir), which stays
        /// visible and untracked so a capture is easy to find and easy to throw away. The two sources
        /// get SEPARATE folders on purpose: the filename is only a capture instant, so a shared folder
        /// would make "which platform produced this?" unanswerable from the path — and the two are
        /// routinely captured minutes apart while chasing the same bug on both.
        public var directory: String {
            switch self {
            case .simulator:
                "tmp/sim-logs"
            case .host:
                "tmp/host-logs"
            }
        }
    }

    /// `<source directory>/<yyyyMMdd-HHmmss>.<ext>` — the capture instant, not the log's own time range.
    public static func archivePath(timestamp: String, style: Style, source: Source = .simulator) -> String {
        "\(source.directory)/\(timestamp).\(style == .ndjson ? "ndjson" : "txt")"
    }

    /// The capture-instant stamp used in the filename. Local time: it is read next to a session a
    /// human just ran, and a UTC stamp would not line up with the clock in their screenshots.
    public static func timestamp(for date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    /// Every device carrying the `(Booted)` marker in `simctl list devices booted` output, tagged with
    /// the `-- <runtime> --` section it sat under. Empty sections (a runtime with nothing booted) are
    /// listed by `simctl` and yield nothing here.
    public static func bootedDevices(inListOutput output: String) -> [BootedDevice] {
        var runtime = ""
        var devices: [BootedDevice] = []
        for line in output.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("-- ") {
                runtime = line
                    .trimmingCharacters(in: CharacterSet(charactersIn: "- "))
                continue
            }
            guard line.contains("(Booted)"),
                  let udidRange = line.range(of: "[0-9A-F-]{36}", options: .regularExpression) else {
                continue
            }
            // The name ends at the parenthesis opening the UDID, NOT at the first " (" on the line:
            // device names contain their own parentheses ("iPad Pro 13-inch (M4)"), which the naive
            // split truncates.
            let nameEnd = line.index(before: udidRange.lowerBound)
            devices.append(BootedDevice(name: String(line[line.startIndex ..< nameEnd])
                    .trimmingCharacters(in: .whitespaces),
                udid: String(line[udidRange]),
                runtime: runtime))
        }
        return devices
    }

    /// The `log show --predicate` expression.
    ///
    /// `process` scopes to the app under debug. `subsystem` narrows further to one of its own
    /// `Logger` subsystems (`FeatureSearch`, …) — the usual reason to reach for this task is
    /// one feature's trace, and the unqualified capture is ~95 % system noise (UIKit EventDispatch,
    /// CFBundle:strings, boringssl).
    public static func predicate(process: String, subsystem: String?) -> String {
        let processClause = "process == \"\(process)\""
        guard let subsystem, !subsystem.isEmpty else {
            return processClause
        }
        return "\(processClause) AND subsystem CONTAINS \"\(subsystem)\""
    }

    /// Arguments for `xcrun simctl spawn <udid> log show …`.
    ///
    /// `--info --debug` are BOTH required: `Logger.debug`/`.info` are off by default in `log show`, and
    /// the app's trace is almost entirely `.debug`, so omitting them yields a near-empty capture that
    /// looks like the app logged nothing.
    public static func logShowArguments(udid: String,
                                        predicate: String,
                                        since: String,
                                        style: Style) -> [String] {
        ["simctl", "spawn", udid, "log"]
            + logShowArguments(predicate: predicate, since: since, style: style)
    }

    /// Arguments for the HOST's own `log show …` — the macOS arm. Same flags as the simulator arm
    /// (`--info --debug` equally load-bearing there: `Logger.debug`/`.info` are off by default in
    /// `log show` whatever the platform), just without the `simctl spawn` prefix, because the macOS app
    /// is an ordinary host process and its entries are already in this Mac's unified log.
    ///
    /// Unlike the simulator arm, the host store DOES retain `.info`/`.debug` for a finished session —
    /// observed while diagnosing B4 P46, where a raw host `log show --info --debug` recovered the app's
    /// lines after the run had ended.
    public static func hostLogShowArguments(predicate: String, since: String, style: Style) -> [String] {
        logShowArguments(predicate: predicate, since: since, style: style)
    }

    /// The `log show` sub-argv both arms share, so a flag can never be added to one and forgotten on
    /// the other.
    private static func logShowArguments(predicate: String, since: String, style: Style) -> [String] {
        [
            "show",
            "--predicate",
            predicate,
            "--style",
            style.rawValue,
            "--info",
            "--debug",
            "--last",
            since
        ]
    }
}
