//
//  StepSummarySection.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The text one `armador test` run appends to GitHub's step summary, kept under GitHub's limit: "each
//  step is restricted to a maximum size of 1MiB", and over it "the upload for the step will fail and an
//  error annotation will be created" (GitHub Docs, *Workflow commands* § Adding a job summary). The
//  limit is the STEP's, and one step can hold several runs' sections, so the room left is the limit
//  minus what the file already holds.
//
//  A summary that does not fit is cut at a line boundary and closed by a notice naming the `build/`
//  file that holds it whole. When not even the notice fits, there is no section (`nil`): nothing is
//  appended and the caller reports it. Pure; byte counts are UTF-8, as GitHub measures the file.
//

import Foundation

public struct StepSummarySection: Sendable, Equatable {
    /// GitHub's per-step job-summary limit, 1 MiB.
    public static let byteLimit = 1_048_576

    /// What to append.
    public let text: String
    /// Whether ``text`` is a cut of the summary closed by the truncation notice.
    public let isTruncated: Bool

    /// - Parameters:
    ///   - markdown: the run summary, as written to `build/TestSummary-<label>.md`.
    ///   - summaryFileName: that file's name, for the truncation notice.
    ///   - existingBytes: the size of the step-summary file before this append.
    ///   - byteLimit: the step's limit; tests pass a small one.
    public init?(markdown: String, summaryFileName: String, existingBytes: Int, byteLimit: Int = Self.byteLimit) {
        let room = byteLimit - existingBytes
        if markdown.utf8.count <= room {
            text = markdown
            isTruncated = false
            return
        }
        let notice = Self.truncationNotice(summaryFileName: summaryFileName)
        let budget = room - notice.utf8.count
        guard budget >= 0 else {
            return nil
        }
        var kept = ""
        var used = 0
        for line in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            let cost = line.utf8.count + 1
            guard used + cost <= budget else {
                break
            }
            kept += line + "\n"
            used += cost
        }
        text = kept + notice
        isTruncated = true
    }

    /// The line that closes a cut summary. It opens with a blank line, so a cut table ends before it.
    public static func truncationNotice(summaryFileName: String) -> String {
        "\n> ⚠︎ **Truncated** — GitHub caps a step's summary at 1 MiB. The full summary is "
            + "`build/\(summaryFileName)`, uploaded with the job's raw build logs.\n"
    }
}
