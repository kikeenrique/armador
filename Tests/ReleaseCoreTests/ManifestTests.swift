//
//  ManifestTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// The release manifest's JSON round-trip and the streamed SHA-256 checksum used to retain artifacts.
@Suite("ReleaseManifest")
struct ManifestTests {
    @Test("round-trips through JSON")
    func roundTrip() throws {
        // Given: a manifest with one artifact.
        let artifact = ReleaseManifest.Artifact(
            platform: .iOS,
            distributionType: .appStore,
            fileName: "ExampleApp-ios-appstore.ipa",
            sha256: "deadbeef",
            byteCount: 42
        )
        let manifest = ReleaseManifest(
            tag: "v2026.07.100",
            version: ReleaseVersion(marketing: "2026.07.100", build: "2607161430"),
            commit: "abc123",
            createdAtUTC: "2026-07-16T14:30:00Z",
            artifacts: [artifact]
        )
        // When: encoding it and decoding the JSON back.
        let data = try manifest.jsonData()
        let decoded = try JSONDecoder().decode(ReleaseManifest.self, from: data)
        // Then: nothing is lost, and the platform is stored by its raw name.
        #expect(decoded == manifest)
        #expect(decoded.buildNumber == "2607161430")
        #expect(decoded.artifacts.first?.platform == "ios")
    }

    @Test("sha256 hashes file contents")
    func checksum() throws {
        // Given: a file holding "hello".
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("release-checksum-\(UInt64(bitPattern: Int64(#line))).bin")
        try Data("hello".utf8).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        // When/Then: hashing it gives the known SHA-256 vector for "hello".
        #expect(try Checksum.sha256(ofFileAt: tmp) == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
    }

    @Test("a re-run for the same build keeps the recorded creation time")
    func createdAtKeptOnRerun() throws {
        // Given: the record of an earlier retain of one build.
        let existing = try ReleaseManifest(
            tag: "v2026.09.100_2609301420",
            version: ReleaseVersion(marketing: "2026.09.100", build: "2609301420"),
            commit: "abc123",
            createdAtUTC: "2026-09-30T14:31:03Z",
            artifacts: []
        ).jsonData()
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let fresh = ISO8601DateFormatter().string(from: now)

        // When/Then: the same build keeps its time; another build, no record or an unreadable one get now.
        #expect(ReleaseManifest.createdAtUTC(existingRecord: existing, build: "2609301420", now: now) == "2026-09-30T14:31:03Z")
        #expect(ReleaseManifest.createdAtUTC(existingRecord: existing, build: "2610011200", now: now) == fresh)
        #expect(ReleaseManifest.createdAtUTC(existingRecord: nil, build: "2609301420", now: now) == fresh)
        #expect(ReleaseManifest.createdAtUTC(existingRecord: Data("not json".utf8), build: "2609301420", now: now) == fresh)
    }

    @Test("release records are kept under documentation/releases")
    func recordsDirectory() {
        let layout = ReleaseLayout(root: URL(fileURLWithPath: "/repo"))
        #expect(layout.releaseRecordsDir.path == "/repo/documentation/releases")
    }
}
