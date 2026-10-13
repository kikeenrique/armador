//
//  CIComment.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The ONE pull-request comment per commit that CI keeps: every test job of both GitHub workflows (the
//  push lane and the PR lane) for that head commit, each in its own section, the whole comment edited in
//  place as jobs finish and as a job is re-run. `armador test-report --post` writes it (``CICommentPoster``).
//
//      ## CI results — 1a2b3c4 · feature/x
//
//      ❌ **1 of 2 jobs failed** · 1 flaky test · updated 2026-09-28 12:34 UTC
//
//      | | Job | Attempt | Tests | Flaky | Test runs | Log |
//      … one row per section, regenerated from each section's status line …
//
//      ### pull-request / Tests (iOS)
//      ❌ **failed** · attempt 2 · tests … · wall … · [job log](…)
//      … the job's runs, as the session report renders them (``TestReport``) …
//
//  MERGING (``merge(existing:own:sha:branch:now:limit:)``): the existing body is split into sections by
//  their visible `### <workflow> / <job>` headings (``sections(in:)``), the posting job's section replaces
//  its own (or is added), every other section is kept byte for byte, and the title, verdict line and
//  overview are regenerated. The sections are ordered by workflow, then job name, so the order never
//  depends on which job finished first.
//
//  SIZE: the body stays within ``TestReport/commentLimit`` UTF-16 units. The posting job's section shrinks
//  first, through ``TestReportDetail``'s levels; then the other sections' details go, largest first, down
//  to their heading and status line (``CICommentSection/condensed()``). A job's row is never dropped.
//
//  Pure: no network, no clock. The comment states facts only — no ticket ids, no hidden markers; the
//  headings the merge reads are the comment's own visible text.
//

import Foundation

public enum CIComment {
    /// `## CI results — 1a2b3c4` — the start every body of the commit's comment has, and what the
    /// comment is found by.
    public static func titlePrefix(sha: String) -> String {
        "## CI results — " + String(sha.prefix(7))
    }

    /// `## CI results — 1a2b3c4 · feature/x`, or without the branch when none is known.
    public static func title(sha: String, branch: String?) -> String {
        titlePrefix(sha: sha) + (branch.map { $0.isEmpty ? "" : " · \($0)" } ?? "")
    }

    /// The body: the title, the verdict line, the overview and the sections, ordered by ``CICommentSection/Key``.
    public static func render(sections: [CICommentSection], sha: String, branch: String?, now: Date) -> String {
        let ordered = sections.sorted { $0.key < $1.key }
        let header = [title(sha: sha, branch: branch), "", verdictLine(ordered, now: now), ""] + overviewLines(ordered)
        return header.joined(separator: "\n") + "\n" + ordered.map(\.text).joined(separator: "\n\n") + "\n"
    }

    /// The comment with `own` in place of this job's section, every other section of `existing` kept.
    ///
    /// - Parameters:
    ///   - existing: the comment's current body, or `nil` for a new comment.
    ///   - own: this job's section at a level of detail (``jobSection(job:records:passes:detail:)``).
    ///   - limit: the size the body must stay within, in UTF-16 code units.
    public static func merge(existing: String?,
                             own: @escaping (TestReportDetail) -> CICommentSection,
                             sha: String,
                             branch: String?,
                             now: Date,
                             limit: Int = TestReport.commentLimit) -> String {
        let ownKey = own(.full).key
        let others = (existing.map(sections(in:)) ?? []).filter { $0.key != ownKey }
        return fit(others: others, own: own, limit: limit) { render(sections: $0, sha: sha, branch: branch, now: now) }
    }

    /// One body from several comments of the same commit (two jobs that each created one): every section
    /// of every body, a section two bodies share taken from the later attempt (the later body on a tie).
    ///
    /// - Parameter bodies: the comments' bodies, oldest first.
    public static func combine(bodies: [String],
                               sha: String,
                               branch: String?,
                               now: Date,
                               limit: Int = TestReport.commentLimit) -> String {
        var byKey: [CICommentSection.Key: CICommentSection] = [:]
        for section in bodies.flatMap(sections(in:)) {
            if let kept = byKey[section.key], (kept.status?.attempt ?? 0) > (section.status?.attempt ?? 0) {
                continue
            }
            byKey[section.key] = section
        }
        return fit(others: Array(byKey.values), own: nil, limit: limit) {
            render(sections: $0, sha: sha, branch: branch, now: now)
        }
    }

    /// The body at the most detail that fits: `own` through every level first, then the others condensed,
    /// largest first. Returns the smallest body when even that is over.
    /// `body` renders the comment around a set of sections (``render(sections:sha:branch:now:)``).
    static func fit(others: [CICommentSection],
                    own: ((TestReportDetail) -> CICommentSection)?,
                    limit: Int,
                    body: ([CICommentSection]) -> String) -> String {
        var text = ""
        for detail in own == nil ? [TestReportDetail.full] : TestReportDetail.allCases {
            text = body(others + (own.map { [$0(detail)] } ?? []))
            if text.utf16.count <= limit {
                return text
            }
        }
        let smallestOwn = own.map { [$0(.overviewOnly)] } ?? []
        var condensed = others
        let largestFirst = condensed.indices.sorted { condensed[$0].text.utf16.count > condensed[$1].text.utf16.count }
        for index in largestFirst {
            condensed[index] = condensed[index].condensed()
            text = body(condensed + smallestOwn)
            if text.utf16.count <= limit {
                return text
            }
        }
        return text
    }

    /// The sections of a body, in the order they appear: each from its heading line to the line before the
    /// next heading, trailing blank lines dropped. What comes before the first heading (the title, verdict
    /// and overview) is regenerated, so it is not returned. `\r\n` reads as `\n`.
    public static func sections(in body: String) -> [CICommentSection] {
        let lines = body.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var sections: [CICommentSection] = []
        var current: (key: CICommentSection.Key, lines: [String])?
        func close() {
            guard var open = current else {
                return
            }
            while open.lines.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
                open.lines.removeLast()
            }
            sections.append(CICommentSection(key: open.key, text: open.lines.joined(separator: "\n")))
        }
        for line in lines {
            if let key = CICommentSection.Key(heading: line) {
                close()
                current = (key, [line])
            } else {
                current?.lines.append(line)
            }
        }
        close()
        return sections
    }
}
