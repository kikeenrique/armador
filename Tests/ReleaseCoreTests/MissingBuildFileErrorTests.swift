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
}
