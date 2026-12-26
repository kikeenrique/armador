//
//  MissingBuildFileErrorTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

/// What `export` and `validate` say when the step before them has not run.
@Suite("MissingBuildFileError")
struct MissingBuildFileErrorTests {
    @Test("each message names the mise task that makes the missing file")
    func messages() {
        // Given / When / Then: no record, no archive and no artifact, each with a command that exists.
        #expect(MissingBuildFileError.versionRecord(.iOS).description
            == "No build/release-version.json — run `mise run archive ios` before exporting.")
        #expect(MissingBuildFileError.archive(.macOS, path: "a.xcarchive").description
            == "No archive at a.xcarchive. Run `mise run archive macos` first.")
        #expect(MissingBuildFileError.appStoreArtifact(.tvOS, path: "a.ipa").description
            == "No artifact at a.ipa. Run `mise run export tvos app-store` first.")
    }

    @Test("an archive of another build is named, with the command that archives under the recorded build")
    func archiveOfAnotherBuildMessage() {
        // Given: no archive under the recorded build, and one under another.
        let error = MissingBuildFileError.archiveOfAnotherBuild(
            .iOS, path: "b.xcarchive", found: "a.xcarchive", recordedBuild: "2607190840"
        )

        // When / Then: the message names both, the command, and that it archives the code as it is now.
        #expect(error.description == "No archive at b.xcarchive, the build in the version record. "
            + "There is one of another build: a.xcarchive. "
            + "Run `mise run archive ios --build 2607190840` first; it archives again, from the code as it is now.")
    }
}
