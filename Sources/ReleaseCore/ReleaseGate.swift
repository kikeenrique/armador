//
//  ReleaseGate.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Whether a release may be built from its tag. The tag is created and pushed first, then everything
//  else: the build must be exactly the pushed tag's commit, with nothing uncommitted, so the GitHub
//  Release, the archive and TestFlight all carry the same code. Pure, so the rules are unit-tested
//  without a git repository; the executable's `ReleaseGit` reads the state.
//

import Foundation

public enum ReleaseGate {
    public struct State: Equatable, Sendable {
        /// The commit the local tag points at; nil when there is no such tag.
        public var tagCommit: String?
        public var head: String
        /// Tracked files with changes (`git status --porcelain --untracked-files=no`).
        public var uncommitted: [String]
        /// The tag's object on the remote (`gh api …/git/ref/tags/<tag>`), nil when it is not there.
        public var remoteTagObject: String?
        /// The local tag's object (`git rev-parse <tag>`).
        public var localTagObject: String?

        public init(tagCommit: String?,
                    head: String,
                    uncommitted: [String],
                    remoteTagObject: String?,
                    localTagObject: String?) {
            self.tagCommit = tagCommit
            self.head = head
            self.uncommitted = uncommitted
            self.remoteTagObject = remoteTagObject
            self.localTagObject = localTagObject
        }
    }

    /// What stops a release from `tag`, in the order to fix it; empty when it may go ahead.
    public static func problems(tag: String, state: State) -> [String] {
        guard let tagCommit = state.tagCommit else {
            return ["No tag \(tag): create it first with `mise run release-tag`."]
        }
        var problems: [String] = []
        if tagCommit != state.head {
            problems.append(
                "HEAD (\(state.head.prefix(12))) isn't \(tag)'s commit (\(tagCommit.prefix(12))): "
                    + "check out the tag's commit, or tag HEAD again."
            )
        }
        if !state.uncommitted.isEmpty {
            problems.append(
                "Uncommitted changes to tracked files (\(state.uncommitted.count)): the build would differ "
                    + "from the tag. Commit or stash them."
            )
        }
        if state.remoteTagObject == nil {
            problems.append("\(tag) isn't on GitHub yet: git push origin \(tag)")
        } else if state.remoteTagObject != state.localTagObject {
            problems.append("\(tag) on GitHub isn't the local tag: one of them was moved.")
        }
        return problems
    }

    /// What already stops a release from `tag` before the tag is pushed: every problem but the missing
    /// push, so a tag that cannot be released is not published first.
    public static func problemsBeforePush(tag: String, state: State) -> [String] {
        var pushed = state
        pushed.remoteTagObject = state.remoteTagObject ?? state.localTagObject
        return problems(tag: tag, state: pushed)
    }
}
