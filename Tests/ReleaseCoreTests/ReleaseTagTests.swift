//
//  ReleaseTagTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// Which tag `release-all` releases.
@Suite("ReleaseTag")
struct ReleaseTagTests {
    private let tagged = ReleaseVersion(marketing: "2026.11.100", build: "2611071307")
    private let lone = ReleaseVersion(marketing: "2026.11.100", build: "2611071542")

    @Test("a lone archive after release-tag does not change what release-all builds")
    func aLoneArchiveDoesNotChangeTheTag() throws {
        // Given: the record as release-tag writes it, then as a lone archive of the same commit replaces it.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tag-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let layout = ReleaseLayout(root: root)
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        try VersionState.write(tagged, commit: "abc", layout: layout)
        try VersionState.write(lone, commit: "abc", layout: layout)

        // When: release-all looks for its tag, with none typed and release-tag's still at HEAD.
        let tag = try ReleaseTag.resolve(typed: nil, atHead: [tagged.tag], recorded: VersionState.read(layout))

        // Then: it is release-tag's, and one line says that the record holds another version.
        #expect(tag.name == "v2026.11.100_2611071307")
        #expect(tag.version == tagged)
        #expect(tag.origin == .head)
        #expect(tag.note == "↷ the version record holds 2026.11.100 (2611071542), as a lone `archive` leaves it: "
            + "releasing the tag at HEAD, v2026.11.100_2611071307")
    }

    @Test("the tag at HEAD is used with nothing to say when the record agrees or there is none")
    func theTagAtHeadAgreesWithTheRecord() throws {
        for recorded in [tagged, nil] {
            // Given / When: a tag at HEAD, and a record of the same version or no record.
            let tag = try ReleaseTag.resolve(typed: nil, atHead: [tagged.tag], recorded: recorded)

            // Then: the tag at HEAD, and no line.
            #expect(tag.name == tagged.tag)
            #expect(tag.origin == .head)
            #expect(tag.note == nil)
        }
    }

    @Test("a typed tag wins over the tags at HEAD and the record")
    func aTypedTagWins() throws {
        // Given / When: a tag typed while another two point at HEAD and the record holds a third version.
        let typed = "v2026.10.100_2610010900"
        let tag = try ReleaseTag.resolve(typed: typed, atHead: [tagged.tag, lone.tag], recorded: lone)

        // Then: the typed one, and no line.
        #expect(tag.name == typed)
        #expect(tag.version == ReleaseVersion(marketing: "2026.10.100", build: "2610010900"))
        #expect(tag.origin == .typed)
        #expect(tag.note == nil)
    }

    @Test("without a release tag at HEAD the recorded one is used, for the gate to judge")
    func theRecordIsTheFallback() throws {
        // Given / When: HEAD has moved past the tag.
        let tag = try ReleaseTag.resolve(typed: nil, atHead: [], recorded: tagged)

        // Then: the record's tag, and no line.
        #expect(tag.name == tagged.tag)
        #expect(tag.version == tagged)
        #expect(tag.origin == .record)
        #expect(tag.note == nil)
    }

    @Test("several release tags at HEAD are refused by name, whatever the record holds")
    func severalTagsAtHeadAreRefused() {
        // Given / When / Then: two tags at HEAD, one of them the recorded one: no guess is made.
        let error = #expect(throws: ReleaseTagError.self) {
            try ReleaseTag.resolve(typed: nil, atHead: [tagged.tag, lone.tag], recorded: lone)
        }
        #expect(error?.description
            == "2 release tags point at HEAD (v2026.11.100_2611071307, v2026.11.100_2611071542): "
            + "type the one to release, `mise run release-all <tag>`.")
    }

    @Test("a lone archive's build is not published under a tag typed for another build")
    func aLoneBuildIsNotFiledUnderATypedTag() {
        // Given / When / Then: the record as a lone archive on the tag's commit leaves it, and the tag typed.
        let error = #expect(throws: ReleaseTagError.self) {
            try ReleaseTag.toPublish(typed: tagged.tag, recorded: lone)
        }
        #expect(error?.description
            == "The last archive is 2026.11.100 (2611071542), not the build of v2026.11.100_2611071307, as after a lone "
            + "`archive`: nothing is filed under that tag. Build the tag with "
            + "`mise run release-all v2026.11.100_2611071307`.")
    }

    @Test("the recorded build is published under its own tag, typed or not")
    func theRecordedBuildIsPublished() throws {
        // Given / When / Then: `release-all` types its tag; a rerun of the step may leave it out.
        #expect(try ReleaseTag.toPublish(typed: tagged.tag, recorded: tagged) == tagged.tag)
        #expect(try ReleaseTag.toPublish(typed: nil, recorded: tagged) == tagged.tag)
    }

    @Test("with no tag anywhere, or a typed name that is no release tag, the message names the first step")
    func noTagIsRefused() {
        // Given / When / Then: nothing at all, then a typed name of another shape, which no other tag replaces.
        #expect(throws: ReleaseTagError.none) {
            try ReleaseTag.resolve(typed: nil, atHead: [], recorded: nil)
        }
        #expect(throws: ReleaseTagError.none) {
            try ReleaseTag.resolve(typed: "2026.11.100", atHead: [tagged.tag], recorded: tagged)
        }
        #expect(ReleaseTagError.none.description
            == "No release tag: start with `mise run release-tag`, push it, then run this.")
    }
}
