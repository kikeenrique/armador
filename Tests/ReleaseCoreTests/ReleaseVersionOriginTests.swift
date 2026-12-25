//
//  ReleaseVersionOriginTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("ReleaseVersionOrigin")
struct ReleaseVersionOriginTests {
    private static let version = ReleaseVersion(marketing: "2026.07.100", build: "2607190836")

    @Test("the stamp line gives both values, their origin, and that the manifests are not it", arguments: [
        (ReleaseVersionOrigin.tag("v2026.07.100_2607190836"), "both from the tag v2026.07.100_2607190836"),
        (.trial, "both computed once for this whole trial"),
        (.command(marketingGiven: false, buildGiven: false), "both computed now"),
        (.command(marketingGiven: true, buildGiven: false), "the version from --marketing, the build computed now"),
        (.command(marketingGiven: false, buildGiven: true), "the version computed now, the build from --build"),
        (.command(marketingGiven: true, buildGiven: true), "from --marketing and --build")
    ])
    func stampLine(origin: ReleaseVersionOrigin, phrase: String) {
        // Given: a version and where it comes from. When: archive announces its stamp.
        let line = origin.stampLine(Self.version)

        // Then: the values, the origin, and what is not the origin.
        #expect(line == "▶︎ stamping version 2026.07.100, build 2607190836: \(phrase), not from the manifests' version settings")
    }

    @Test("only release-all's archives, real or trial, count as run by release-all")
    func isReleaseAll() {
        // Given / When / Then: the two release-all origins, then a lone archive's.
        #expect(ReleaseVersionOrigin.tag("v2026.07.100_2607190836").isReleaseAll)
        #expect(ReleaseVersionOrigin.trial.isReleaseAll)
        #expect(!ReleaseVersionOrigin.command(marketingGiven: true, buildGiven: true).isReleaseAll)
    }
}
