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

@Suite("watchOS is not released, and neither watchOS nor tvOS is run or captured")
struct PlatformReleaseRefusalTests {
    @Test("the releasable platforms are every platform but watchOS")
    func releasable() {
        // Given/When/Then: both are known; the watch alone is left out of the release set.
        #expect(Platform(rawValue: "watchos") == .watchOS)
        #expect(Platform(rawValue: "tvos") == .tvOS)
        #expect(Platform.releasable == [.iOS, .macOS, .visionOS, .tvOS])
        #expect(!Platform.watchOS.isReleasable)
    }

    @Test("a platform is run and captured by a rule of its own, which leaves out watchOS and tvOS")
    func runAndCapture() {
        // Given/When: the platforms an app is run and captured on.
        let supported = Platform.allCases.filter(\.supportsRunAndCapture)

        // Then: tvOS is not among them although it is released.
        #expect(supported == [.iOS, .macOS, .visionOS])
    }

    @Test("every release command takes tvOS", arguments: ["archive", "export", "validate", "upload", "status", "--platforms"])
    func tvIsReleased(command: String) throws {
        // Given/When/Then: the command, as it names itself, asked for the TV, refuses nothing.
        try Platform.tvOS.requireReleasable(by: command)
    }

    @Test("every run and capture command refuses tvOS with one line that does not deny its release", arguments: [
        "run", "shot", "crashes", "sim-logs"
    ])
    func tvRefusalLine(command: String) {
        // Given/When: the command, as it names itself, asked for the TV.
        let expected = PlatformSupportError(platform: .tvOS, command: command)
        #expect(throws: expected) {
            try Platform.tvOS.requireRunAndCapture(by: command)
        }

        // Then: the command, the platform, and what armador does and does not do for it.
        #expect(expected.description
            == "\(command) does not support tvos (armador builds, tests and releases a tvOS app, and does not run or capture it)")
    }

    @Test("a release command and a run command refuse watchOS with one line naming the command")
    func refusalLine() throws {
        // Given/When: archive and run asked for the watch, and for iOS.
        #expect(throws: PlatformSupportError(platform: .watchOS, command: "archive")) {
            try Platform.watchOS.requireReleasable(by: "archive")
        }
        #expect(throws: PlatformSupportError(platform: .watchOS, command: "run")) {
            try Platform.watchOS.requireRunAndCapture(by: "run")
        }
        try Platform.iOS.requireReleasable(by: "archive")
        try Platform.iOS.requireRunAndCapture(by: "run")

        // Then: the line says what watchOS is, the command, and why.
        #expect(PlatformSupportError(platform: .watchOS, command: "archive").description
            == "watchos is a test-and-build platform; archive does not support it (a watch app ships inside its iOS app)")
    }

    @Test("--platforms refuses watchos; an unknown name lists only the releasable ones")
    func parseRefusesTestOnly() {
        // Given/When/Then: the test-and-build platform named in a release list.
        #expect(throws: PlatformSupportError(platform: .watchOS, command: "--platforms")) {
            try Platform.parse(list: "ios,watchos")
        }
        #expect(PlatformListError.unknown("android").description.hasSuffix("Valid: ios, macos, visionos, tvos."))
    }

    @Test("no distribution type supports watchOS")
    func noDistribution() {
        // Given/When/Then: every type refuses it, so no export or staging loop reaches it.
        for type in DistributionType.allCases {
            #expect(!type.supports(.watchOS))
        }
    }

    @Test("staged-artifact bookkeeping visits tvOS and never watchOS")
    func staging() {
        // Given: a layout whose build folder does not exist, so nothing is staged.
        let layout = ReleaseLayout(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)"))

        // When: everything is to be cleared.
        let cleared = StagedArtifact.toClear(for: Platform.allCases, build: "1", layout: layout)

        // Then: the TV's artifacts are named, and no watch artifact is.
        #expect(cleared.contains { $0.0 == .tvOS })
        #expect(!cleared.contains { $0.0 == .watchOS })
    }
}
