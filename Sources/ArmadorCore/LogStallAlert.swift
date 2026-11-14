//
//  LogStallAlert.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// What `armador test` says when its raw log stalls (``LogStallDetector``): the console line, the
/// GitHub Actions annotation and the PR comment's body, all of which state that nothing was killed.
/// `specs/build-and-commands.md` § *`armador test` — options, banner, exit codes*.
public struct LogStallAlert: Sendable, Equatable {
    /// The run's label (`--label`, with the device suffix); empty for an unlabelled run.
    public let label: String
    /// The raw log's path as the console shows it, e.g. `build/xcodebuild-UITests-iOS.log`.
    public let logPath: String
    /// How long the log has been silent.
    public let silence: Duration
    /// The last line the log holds, or `nil` when the run has written none.
    public let lastLine: String?

    /// The run as the messages name it.
    public var runName: String {
        Self.runName(label: label)
    }

    /// The silence in whole minutes.
    public var minutes: Int {
        Self.wholeMinutes(silence)
    }

    /// The last line as the console shows it.
    var quotedLastLine: String {
        lastLine.map { "«\($0)»" } ?? "none yet"
    }

    /// The console line, printed on every stall, locally and on CI.
    public var consoleLine: String {
        "⚠︎ stall: \(runName) — no new line in \(logPath) for \(minutes) min; nothing is killed, the run "
            + "continues. Last line: \(quotedLastLine)"
    }

    /// The GitHub Actions `::warning` workflow command carrying the console line's message.
    public var annotation: String {
        let title = "armador test stalled: \(runName)"
        let message = "No new line in \(logPath) for \(minutes) min; nothing is killed, the run continues. "
            + "Last line: \(quotedLastLine)"
        return "::warning title=\(Self.escapedProperty(title))::\(Self.escapedData(message))"
    }

    public init(label: String, logPath: String, silence: Duration, lastLine: String?) {
        self.label = label
        self.logPath = logPath
        self.silence = silence
        self.lastLine = lastLine
    }

    /// The console line when the log speaks again after a stall.
    public static func resumedLine(label: String, silence: Duration) -> String {
        "▶ stall: \(runName(label: label)) — the log resumed after \(wholeMinutes(silence)) min of silence"
    }

    static func runName(label: String) -> String {
        label.isEmpty ? "the unlabelled run" : label
    }

    static func wholeMinutes(_ duration: Duration) -> Int {
        Int(duration.components.seconds / 60)
    }

    /// A code fence longer than any backtick run in `text`, so the line cannot close it.
    static func fence(for text: String) -> String {
        var longest = 0
        var current = 0
        for character in text {
            current = character == "`" ? current + 1 : 0
            longest = max(longest, current)
        }
        return String(repeating: "`", count: max(3, longest + 1))
    }

    /// A workflow command's message, escaped as GitHub's runner reads it.
    static func escapedData(_ text: String) -> String {
        text.replacingOccurrences(of: "%", with: "%25")
            .replacingOccurrences(of: "\r", with: "%0D")
            .replacingOccurrences(of: "\n", with: "%0A")
    }

    /// A workflow command's property value, which also escapes `:` and `,`.
    static func escapedProperty(_ text: String) -> String {
        escapedData(text)
            .replacingOccurrences(of: ":", with: "%3A")
            .replacingOccurrences(of: ",", with: "%2C")
    }

    /// The PR comment's body: which job and run stalled, for how long, the last log line, and that
    /// nothing was killed. Its title is not the CI results comment's, so `test-report --post` never
    /// merges it.
    ///
    /// - Parameters:
    ///   - context: The run on GitHub Actions.
    ///   - job: The job's id (`GITHUB_JOB`).
    ///   - runURL: The workflow run's page.
    public func commentBody(context: CICommentContext, job: String, runURL: String) -> String {
        let commit = String(context.sha.prefix(7))
        var lines = [
            "## ⚠︎ Test run stalled — \(runName) · \(commit)",
            "",
            "`armador test` in **\(context.workflow) / \(job)** (attempt \(context.runAttempt)) has written no new "
                + "line to `\(logPath)` for **\(minutes) minutes**. Nothing was killed: the run continues, and "
                + "this job's results follow in the CI results comment when it ends.",
            "",
            "Last log line:",
            ""
        ]
        if let lastLine {
            let fence = Self.fence(for: lastLine)
            lines += [fence, lastLine, fence]
        } else {
            lines.append("_none — the run has written no line yet_")
        }
        lines += ["", "[Workflow run](\(runURL))", ""]
        return lines.joined(separator: "\n")
    }
}
