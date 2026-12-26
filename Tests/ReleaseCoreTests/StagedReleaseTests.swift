//
//  StagedReleaseTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// Which staged artifacts `testflight` (one platform) and `upload-all` (one or several) send, and
/// `publish-release` files.
@Suite("StagedRelease")
struct StagedReleaseTests {
    private let tagged = ReleaseVersion(marketing: "2026.11.100", build: "2611071307")
    private let lone = ReleaseVersion(marketing: "2026.11.100", build: "2611071542")
    private var tags: [String: String] {
        [tagged.tag: "abc"]
    }

    private func artifact(_ platform: Platform, _ build: String?) -> StagedRelease.Artifact {
        StagedRelease.Artifact(platform: platform, build: build)
    }

    /// Runs `body` with a build folder of its own.
    private func withLayout(_ body: (ReleaseLayout) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("staged-release-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let layout = ReleaseLayout(root: root)
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        try body(layout)
    }

    /// Leaves in `layout` what an archive of `version` at `commit` and its app-store export leave.
    private func build(_ version: ReleaseVersion, commit: String, _ platform: Platform, in layout: ReleaseLayout) throws {
        try VersionState.write(version, commit: commit, layout: layout)
        try Data("artifact".utf8).write(to: layout.artifactURL(platform, .appStore))
        try StagedArtifact.recordBuild(version.build, platform, .appStore, layout: layout)
    }

    /// What an upload of `platforms` asks: `testflight` with its one platform, `upload-all` with its list.
    private func check(_ platforms: [Platform], in layout: ReleaseLayout) throws {
        try StagedRelease.check(StagedRelease.appStoreArtifacts(platforms, layout: layout),
                                tags: tags,
                                record: StagedRelease.Record.read(layout))
    }

    @Test("a lone archive and export on a tag's commit are refused, for one platform as for several")
    func aLoneBuildIsRefused() throws {
        try withLayout { layout in
            // Given: a tag's commit, archived and exported by the lone steps, which compute a build of their own.
            try build(lone, commit: "abc", .iOS, in: layout)
            try build(lone, commit: "abc", .macOS, in: layout)

            // When / Then: neither one platform nor both are sent.
            #expect(throws: StagedReleaseError.untagged(build: lone.build, platforms: [.iOS])) {
                try check([.iOS], in: layout)
            }
            #expect(throws: StagedReleaseError.untagged(build: lone.build, platforms: [.iOS, .macOS])) {
                try check([.iOS, .macOS], in: layout)
            }
        }
    }

    @Test("a release left with --no-upload is sent later, one platform per run or all together")
    func aReleaseIsSentLater() throws {
        try withLayout { layout in
            // Given: one tag released with --no-upload, a platform per run.
            try build(tagged, commit: "abc", .iOS, in: layout)
            try build(tagged, commit: "abc", .macOS, in: layout)

            // When / Then: `testflight` sends each platform and `upload-all` both, wherever HEAD is by then.
            try check([.iOS], in: layout)
            try check([.macOS], in: layout)
            try check([.iOS, .macOS], in: layout)
        }
    }

    @Test("a release that stopped midway is run again for the rest, and all of it is sent")
    func aStoppedReleaseIsRunAgain() throws {
        try withLayout { layout in
            // Given: a release that staged iOS and stopped before the Mac, with the tag's version recorded.
            try build(tagged, commit: "abc", .iOS, in: layout)
            #expect(throws: StagedReleaseError.unknownBuild(.macOS)) {
                try check([.macOS], in: layout)
            }

            // When: the tag is released again for the Mac alone, which clears and builds that platform.
            for (platform, type) in StagedArtifact.toClear(for: [.macOS], build: tagged.build, layout: layout) {
                StagedArtifact.remove(platform, type, layout: layout)
            }
            try build(tagged, commit: "abc", .macOS, in: layout)

            // Then: iOS is still staged, and each platform and both are sent.
            try check([.iOS], in: layout)
            try check([.macOS], in: layout)
            try check([.iOS, .macOS], in: layout)
        }
    }

    @Test("publish-release does not file the build of a lone archive, which no tag names")
    func aLoneBuildIsNotFiled() throws {
        try withLayout { layout in
            // Given: a lone archive and export, so the recorded build is the one publish-release would file.
            try build(lone, commit: "abc", .iOS, in: layout)
            let record = try #require(StagedRelease.Record.read(layout))

            // When / Then: it is refused, and filed only once a release tag names that version.
            let filed = [artifact(.iOS, record.version.build)]
            #expect(throws: StagedReleaseError.untagged(build: lone.build, platforms: [.iOS])) {
                try StagedRelease.check(filed, tags: tags, record: record)
            }
            try StagedRelease.check(filed, tags: [lone.tag: "abc"], record: record)
        }
    }

    @Test("a lone archive made after a release does not hold back the release still staged")
    func aLaterLoneArchiveDoesNotMatter() throws {
        try withLayout { layout in
            // Given: a staged release, then a lone archive, which rewrites the version record and exports nothing.
            try build(tagged, commit: "abc", .iOS, in: layout)
            try VersionState.write(lone, commit: "def", layout: layout)

            // When / Then: the staged artifact is judged by its own build.
            try check([.iOS], in: layout)
        }
    }

    @Test("a step redone by hand with the tag's version is sent only from the tag's commit")
    func aRedoneStepNeedsTheTagsCommit() throws {
        try withLayout { layout in
            // Given / When / Then: `archive --build --marketing` with the tag's values at the tag's commit goes.
            try build(tagged, commit: "abc", .iOS, in: layout)
            try check([.iOS], in: layout)

            // Given / When / Then: the same from another commit does not.
            try build(tagged, commit: "def", .iOS, in: layout)
            #expect(throws: StagedReleaseError.otherCommit(tag: tagged.tag, tagCommit: "abc", buildCommit: "def")) {
                try check([.iOS], in: layout)
            }
        }
    }

    @Test("a tag's build number under another marketing version is not the tag's build")
    func theMarketingVersionCounts() {
        // Given: an archive that was given the tag's build number and computed another marketing version.
        let record = StagedRelease.Record(version: ReleaseVersion(marketing: "2026.12.100", build: tagged.build), commit: "abc")

        // When / Then: no tag names that version.
        #expect(throws: StagedReleaseError.untagged(build: tagged.build, platforms: [.iOS])) {
            try StagedRelease.check([artifact(.iOS, tagged.build)], tags: tags, record: record)
        }
    }

    @Test("without a record, or without its commit, the tag's name decides")
    func theRecordMayBeMissing() throws {
        // Given / When / Then: no record at all, then one that holds no commit.
        try StagedRelease.check([artifact(.iOS, tagged.build)], tags: tags, record: nil)
        try StagedRelease.check([artifact(.iOS, tagged.build)],
                                tags: tags,
                                record: StagedRelease.Record(version: tagged, commit: nil))
    }

    @Test("platforms of different builds, and an artifact with no recorded build, are refused")
    func unknownAndMixedBuilds() {
        // Given / When / Then: two builds, one of them a release's; then nothing recorded for one platform.
        let mixed = [artifact(.iOS, tagged.build), artifact(.macOS, nil)]
        #expect(throws: StagedReleaseError.severalBuilds(mixed)) {
            try StagedRelease.check(mixed, tags: tags, record: nil)
        }
        #expect(throws: StagedReleaseError.unknownBuild(.iOS)) {
            try StagedRelease.check([artifact(.iOS, nil)], tags: tags, record: nil)
        }
    }

    @Test("each refusal says what was found and what to run")
    func messages() {
        // Given / When / Then: the four refusals.
        #expect(StagedReleaseError.severalBuilds([artifact(.iOS, "1"), artifact(.macOS, nil)]).description
            == "Staged app-store artifacts are not from one build (ios=1, macos=unknown). Re-export them from the same build.")
        #expect(StagedReleaseError.unknownBuild(.iOS).description
            == "No app-store artifact with a recorded build is staged for ios. Build the release with `mise run release-all`.")
        #expect(StagedReleaseError.untagged(build: "2611071542", platforms: [.iOS]).description
            == "The staged build 2611071542 (ios) is no release's: no release tag names it, as after a lone `archive`. "
            + "Build the release with `mise run release-all`.")
        #expect(StagedReleaseError.otherCommit(tag: tagged.tag, tagCommit: "abc", buildCommit: "def").description
            == "The staged build carries v2026.11.100_2611071307's version but was archived from def, not the "
            + "tag's commit abc. Check out the tag's commit and run `mise run release-all v2026.11.100_2611071307`.")
    }
}
