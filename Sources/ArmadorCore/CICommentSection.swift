//
//  CICommentSection.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One job's section of the PR comment (``CIComment``): the text from its visible heading
//  `### <workflow> / <job>` up to the next section, with no trailing blank line. The line after the
//  heading is the job's status line (``CICommentStatus``), which the comment's overview row is regenerated
//  from; the rest is the per-run detail. A section another job wrote is kept byte for byte — only
//  ``condensed()`` ever rewrites it, to fit the comment under GitHub's size limit. Pure.
//

public struct CICommentSection: Sendable, Equatable {
    /// A section's identity: its workflow and job display name, ordered workflow first.
    public struct Key: Sendable, Hashable, Comparable {
        public let workflow: String
        public let job: String

        /// `push / Build & Unit Tests`.
        public var name: String {
            "\(workflow) / \(job)"
        }

        /// `### push / Build & Unit Tests`.
        public var heading: String {
            CICommentSection.headingPrefix + name
        }

        public init(workflow: String, job: String) {
            self.workflow = workflow
            self.job = job
        }

        /// The key a heading line names, or `nil` for a line that is not a section heading.
        public init?(heading line: String) {
            guard line.hasPrefix(CICommentSection.headingPrefix) else {
                return nil
            }
            let name = line.dropFirst(CICommentSection.headingPrefix.count)
            guard let separator = name.range(of: " / ") else {
                return nil
            }
            workflow = String(name[..<separator.lowerBound])
            job = String(name[separator.upperBound...])
        }

        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.workflow == rhs.workflow ? lhs.job < rhs.job : lhs.workflow < rhs.workflow
        }
    }

    /// Every section heading starts with this; nothing else in the comment does.
    public static let headingPrefix = "### "

    /// What a condensed section says in place of its details: where the full run summary is — each
    /// run's `build/TestSummary-<label>.md`, uploaded in the job's raw-build-logs artifact.
    public static let condensedNote = "_The per-run details are left out to keep this comment under GitHub's size limit; "
        + "each run's `build/TestSummary-<label>.md`, in the job's build-logs artifact, has them._"

    public let key: Key
    /// The heading line first; no trailing newline.
    public let text: String

    /// The first non-empty line after the heading, or `nil` when there is none.
    public var statusLine: String? {
        text.split(separator: "\n", omittingEmptySubsequences: true).dropFirst().first.map(String.init)
    }

    /// The status the status line states, or `nil` when it does not read as one.
    public var status: CICommentStatus? {
        statusLine.flatMap(CICommentStatus.init(line:))
    }

    public init(key: Key, text: String) {
        self.key = key
        self.text = text
    }

    /// The heading and the status line only, with a line saying the details were left out.
    public func condensed() -> CICommentSection {
        let lines = [key.heading] + (statusLine.map { [$0] } ?? []) + ["", Self.condensedNote]
        return CICommentSection(key: key, text: lines.joined(separator: "\n"))
    }
}
