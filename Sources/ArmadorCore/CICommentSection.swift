//
//  CICommentSection.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One job's section of the PR comment (``CIComment``): its heading, the status line the overview
/// row is regenerated from (``CICommentStatus``), then the per-run detail.
///
/// A section another job wrote is kept byte for byte; only ``condensed()`` rewrites it, to fit the
/// comment under GitHub's size limit.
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

    /// What a condensed section says in place of its details: where each run's full summary is.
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
