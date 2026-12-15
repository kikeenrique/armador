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

@Suite("watchOS is a test-and-build platform")
struct PlatformReleaseRefusalTests {
    @Test("the releasable platforms are every platform but watchOS")
    func releasable() {
        // Given/When/Then: watchOS is known, and left out of the release set.
        #expect(Platform(rawValue: "watchos") == .watchOS)
        #expect(Platform.releasable == [.iOS, .macOS, .visionOS])
        #expect(!Platform.watchOS.isReleasable)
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

    @Test("--platforms refuses watchos; an unknown name lists only the releasable ones")
    func parseRefusesWatch() {
        // Given/When/Then: the watch named in a release list.
        #expect(throws: PlatformSupportError(platform: .watchOS, command: "--platforms")) {
            try Platform.parse(list: "ios,watchos")
        }
        #expect(!PlatformListError.unknown("tvos").description.contains("watchos"))
    }

    @Test("no distribution type supports watchOS")
    func noDistribution() {
        // Given/When/Then: every type refuses the watch, so no export or staging loop reaches it.
        for type in DistributionType.allCases {
            #expect(!type.supports(.watchOS))
        }
    }

    @Test("staged-artifact bookkeeping never visits watchOS")
    func staging() {
        // Given: a layout whose build folder does not exist, so nothing is staged.
        let layout = ReleaseLayout(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)"))

        // When: everything is to be cleared.
        let cleared = StagedArtifact.toClear(for: Platform.allCases, build: "1", layout: layout)

        // Then: no watch artifact is named.
        #expect(!cleared.contains { $0.0 == .watchOS })
    }
}
