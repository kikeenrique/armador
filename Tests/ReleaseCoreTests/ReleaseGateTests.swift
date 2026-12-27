//
//  ReleaseGateTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

/// The tag comes first: a release builds only its pushed tag's commit.
@Suite("ReleaseGate")
struct ReleaseGateTests {
    private let tag = "v2026.11.100_2611071307"

    private func state(tagCommit: String? = "abc",
                       head: String = "abc",
                       uncommitted: [String] = [],
                       remote: String? = "obj",
                       local: String? = "obj") -> ReleaseGate.State {
        ReleaseGate.State(tagCommit: tagCommit,
                          head: head,
                          uncommitted: uncommitted,
                          remoteTagObject: remote,
                          localTagObject: local)
    }

    @Test("a pushed tag at a clean HEAD may be released")
    func aPushedTagAtACleanHeadMayBeReleased() {
        // Given/When/Then: the tag is HEAD's commit, nothing is uncommitted, GitHub has the same tag.
        #expect(ReleaseGate.problems(tag: tag, state: state()).isEmpty)
    }

    @Test("without the tag nothing else is checked")
    func withoutTheTagNothingElseIsChecked() {
        // Given: no local tag (and so none on GitHub).
        let problems = ReleaseGate.problems(tag: tag, state: state(tagCommit: nil, remote: nil))
        // Then: the one problem names the step that creates it.
        #expect(problems.count == 1)
        #expect(problems.first?.contains("release-tag") == true)
    }

    @Test("a lone archive's version, which nobody tagged, is refused as a missing tag")
    func aLoneArchivesVersionIsRefused() {
        // Given: the tag a lone archive's record names; HEAD carries release-tag's, which the gate is not asked about.
        let untagged = "v2026.11.100_2611071542"
        // When: the gate judges it.
        let problems = ReleaseGate.problems(tag: untagged, state: state(tagCommit: nil, remote: nil, local: nil))
        // Then: the release stops, and this one line is all it says.
        #expect(problems == ["No tag v2026.11.100_2611071542: create it first with `mise run release-tag`."])
    }

    @Test("every other problem is listed, in the order to fix it")
    func everyOtherProblemIsListed() {
        // Given: HEAD moved, a tracked file changed, the tag not pushed.
        let problems = ReleaseGate.problems(tag: tag,
                                            state: state(head: "def", uncommitted: [" M a.swift"], remote: nil))
        // Then: all three are reported, the push last.
        #expect(problems.count == 3)
        #expect(problems.last == "\(tag) isn't on GitHub yet: git push origin \(tag)")
    }

    @Test("a tag that differs between GitHub and the local repository is refused")
    func aMovedTagIsRefused() {
        #expect(ReleaseGate.problems(tag: tag, state: state(remote: "other")).count == 1)
    }

    @Test("before the push, only the missing push is no problem")
    func beforeThePush() {
        // Given: a tag not on GitHub at a clean HEAD, the same with a changed file, and one GitHub has as another object.
        let ready = state(remote: nil)
        let changed = state(uncommitted: [" M a.swift"], remote: nil)
        let moved = state(remote: "other")

        // When / Then: the first may be pushed; the others are stopped by the gate's own lines.
        #expect(ReleaseGate.problemsBeforePush(tag: tag, state: ready).isEmpty)
        #expect(ReleaseGate.problemsBeforePush(tag: tag, state: changed)
            == ReleaseGate.problems(tag: tag, state: state(uncommitted: [" M a.swift"])))
        #expect(ReleaseGate.problemsBeforePush(tag: tag, state: moved) == ReleaseGate.problems(tag: tag, state: moved))
        #expect(ReleaseGate.problemsBeforePush(tag: tag, state: changed).count == 1)
    }

    @Test("a tag names its version, and any other shape names none")
    func aTagNamesItsVersion() {
        #expect(ReleaseVersion(tag: tag) == ReleaseVersion(marketing: "2026.11.100", build: "2611071307"))
        #expect(ReleaseVersion(tag: ReleaseVersion(marketing: "2026.12.100", build: "2612010900").tag)?.build == "2612010900")
        #expect(ReleaseVersion(tag: "2026.11.100_2611071307") == nil)
        #expect(ReleaseVersion(tag: "v2026.11.100") == nil)
        #expect(ReleaseVersion(tag: "v2026.11.100_26a") == nil)
    }
}
