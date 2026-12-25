//
//  PlatformReleaseRefusalTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore
import Testing

@Suite("watchOS and tvOS are test-and-build platforms")
struct PlatformReleaseRefusalTests {
    @Test("the releasable platforms are every platform but watchOS and tvOS")
    func releasable() {
        // Given/When/Then: both are known, and left out of the release set.
        #expect(Platform(rawValue: "watchos") == .watchOS)
        #expect(Platform(rawValue: "tvos") == .tvOS)
        #expect(Platform.releasable == [.iOS, .macOS, .visionOS])
        #expect(!Platform.watchOS.isReleasable)
        #expect(!Platform.tvOS.isReleasable)
    }

    @Test("every release, run and capture command refuses tvOS with one line naming the command", arguments: [
        "archive", "export", "validate", "upload", "status", "run", "shot", "crashes", "sim-logs"
    ])
    func tvRefusalLine(command: String) {
        // Given/When: the command, as it names itself, asked for the TV.
        let expected = PlatformSupportError(platform: .tvOS, command: command)
        #expect(throws: expected) {
            try Platform.tvOS.requireReleasable(by: command)
        }

        // Then: the watch's line, with the TV's own reason and no word of a watch.
        #expect(expected.description
            == "tvos is a test-and-build platform; \(command) does not support it (armador only builds and tests a tvOS app)")
    }

    @Test("a release command refuses watchOS with one line naming the command")
    func refusalLine() throws {
        // Given/When: archive asked for the watch, and for iOS.
        #expect(throws: PlatformSupportError(platform: .watchOS, command: "archive")) {
            try Platform.watchOS.requireReleasable(by: "archive")
        }
        try Platform.iOS.requireReleasable(by: "archive")

        // Then: the line says what watchOS is, the command, and why.
        #expect(PlatformSupportError(platform: .watchOS, command: "archive").description
            == "watchos is a test-and-build platform; archive does not support it (a watch app ships inside its iOS app)")
    }

    @Test("--platforms refuses watchos and tvos; an unknown name lists only the releasable ones",
          arguments: [Platform.watchOS, .tvOS])
    func parseRefusesTestOnly(platform: Platform) {
        // Given/When/Then: the test-and-build platform named in a release list.
        #expect(throws: PlatformSupportError(platform: platform, command: "--platforms")) {
            try Platform.parse(list: "ios,\(platform.rawValue)")
        }
        #expect(!PlatformListError.unknown("android").description.contains(platform.rawValue))
    }

    @Test("no distribution type supports watchOS or tvOS")
    func noDistribution() {
        // Given/When/Then: every type refuses both, so no export or staging loop reaches them.
        for type in DistributionType.allCases {
            #expect(!type.supports(.watchOS))
            #expect(!type.supports(.tvOS))
        }
    }

    @Test("staged-artifact bookkeeping never visits watchOS or tvOS")
    func staging() {
        // Given: a layout whose build folder does not exist, so nothing is staged.
        let layout = ReleaseLayout(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)"))

        // When: everything is to be cleared.
        let cleared = StagedArtifact.toClear(for: Platform.allCases, build: "1", layout: layout)

        // Then: no watch or TV artifact is named.
        #expect(!cleared.contains { $0.0 == .watchOS || $0.0 == .tvOS })
    }
}
