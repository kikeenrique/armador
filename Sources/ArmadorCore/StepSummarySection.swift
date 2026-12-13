//
//  StepSummarySection.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The text one `armador test` run appends to GitHub's step summary, kept under GitHub's per-step
/// limit, over which the step's summary upload fails (GitHub Docs, *Workflow commands* § Adding a job
/// summary).
///
/// The limit is the step's and one step can hold several runs' sections, so the room is the limit
/// minus what the file already holds. A summary that does not fit is cut at a line and closed by a
/// notice naming the `build/` file; when not even the notice fits, there is no section. Byte counts are
/// UTF-8, as GitHub measures the file.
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
