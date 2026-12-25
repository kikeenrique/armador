//
//  ReleaseTrialTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("ReleaseTrial")
struct ReleaseTrialTests {
    private let version = ReleaseVersion(marketing: "2026.07.100", build: "2607190836")

    private func trial(dirty: Bool) -> ReleaseTrial {
        ReleaseTrial(version: version, commit: "0123456789abcdef", hasUncommittedChanges: dirty)
    }

    @Test("a trial names the commit it builds, and uncommitted changes when there are some")
    func openingLine() {
        // Given / When / Then: a clean tree, then one with changes.
        #expect(trial(dirty: false).openingLine
            == "↷ trial: no tag is needed and the working tree's state is not checked; building 0123456789ab")
        #expect(trial(dirty: true).openingLine.hasSuffix("building 0123456789ab + uncommitted changes"))
    }

    @Test("the summary opens with the trial, and says what was done and that a release computes its own version")
    func summary() {
        // Given / When: a trial of two platforms from a tree with changes.
        let summary = trial(dirty: true).summary(platforms: [.iOS, .macOS], skipValidate: false)

        // Then: the first line cannot be read as a release's.
        #expect(summary == """
        ✓ TRIAL only: nothing was tagged, published or uploaded.
          ios,macos: archived, exported and validated, as 2026.07.100 (2607190836), from 0123456789ab + uncommitted changes.
          A real release computes its own version and build number in its tag: mise run release-tag
        """)
    }

    @Test("a summary without validation claims none")
    func summaryWithoutValidation() {
        // Given / When: the validation was skipped.
        let summary = trial(dirty: false).summary(platforms: [.iOS], skipValidate: true)

        // Then: it says so, with the flag.
        #expect(summary.contains("ios: archived and exported, NOT validated (--skip-validate), as"))
    }

    @Test("a trial refuses a tag and the upload's flags, and nothing else")
    func refusal() {
        // Given / When / Then: a plain trial, a tag, then the flags alone and together.
        #expect(ReleaseTrial.refusal(tag: nil, noUpload: false, skipUploadCheck: false) == nil)
        #expect(ReleaseTrial.refusal(tag: version.tag, noUpload: false, skipUploadCheck: false)
            == "--trial builds HEAD and takes no tag (v2026.07.100_2607190836): drop one of the two.")
        #expect(ReleaseTrial.refusal(tag: nil, noUpload: false, skipUploadCheck: true)
            == "--trial uploads nothing and runs no upload check: drop --skip-upload-check.")
        #expect(ReleaseTrial.refusal(tag: nil, noUpload: true, skipUploadCheck: true)?
            .hasSuffix("drop --no-upload and --skip-upload-check.") == true)
    }

    @Test("nothing a trial stages is where a real release looks")
    func stagingIsApart() throws {
        // Given: a repository, its release layout and its trial layout.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("trial-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let release = ReleaseLayout(root: root)
        let layout = release.trial
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)

        // When: a trial records its version and stages an export.
        try VersionState.write(version, commit: "abc", layout: layout)
        try Data("artifact".utf8).write(to: layout.artifactURL(.iOS, .appStore))
        try StagedArtifact.recordBuild(version.build, .iOS, .appStore, layout: layout)

        // Then: the trial finds both, and the release finds no version, no artifact and another archive
        // path even for the same build number.
        #expect(VersionState.read(layout) == version)
        #expect(StagedArtifact.build(.iOS, .appStore, layout: layout) == version.build)
        #expect(VersionState.read(release) == nil)
        #expect(!FileManager.default.fileExists(atPath: release.artifactURL(.iOS, .appStore).path))
        #expect(layout.archiveURL(.iOS, version: version) != release.archiveURL(.iOS, version: version))
        #expect(layout.archiveURL(.iOS, version: version).path.hasPrefix(root.appendingPathComponent("build/trial/").path))
    }
}
