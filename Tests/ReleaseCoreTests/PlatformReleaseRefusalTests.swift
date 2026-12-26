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

@Suite("watchOS is not released or run; tvOS is, and its crashes and logs are not read")
struct PlatformReleaseRefusalTests {
    @Test("the releasable platforms are every platform but watchOS")
    func releasable() {
        // Given/When/Then: both are known; the watch alone is left out of the release set.
        #expect(Platform(rawValue: "watchos") == .watchOS)
        #expect(Platform(rawValue: "tvos") == .tvOS)
        #expect(Platform.releasable == [.iOS, .macOS, .visionOS, .tvOS])
        #expect(!Platform.watchOS.isReleasable)
    }

    @Test("each run command has its own platforms: macOS where no simulator is needed, watchOS in none", arguments: [
        (AppRunCommand.run, [Platform.iOS, .macOS, .visionOS, .tvOS]),
        (.shot, [.iOS, .visionOS, .tvOS]),
        (.simPrep, [.iOS, .visionOS, .tvOS]),
        (.crashes, [.iOS, .macOS, .visionOS]),
        (.simLogs, [.iOS, .macOS, .visionOS])
    ])
    func runCommands(command: AppRunCommand, expected: [Platform]) throws {
        // Given/When: the platforms the command works on.
        let supported = Platform.allCases.filter { $0.supports(command) }

        // Then: they are the expected ones, and the check lets each through and stops every other.
        #expect(supported == expected)
        for platform in Platform.allCases {
            if expected.contains(platform) {
                try platform.requireSupport(of: command)
            } else {
                #expect(throws: PlatformSupportError(platform: platform, command: command.rawValue)) {
                    try platform.requireSupport(of: command)
                }
            }
        }
    }

    @Test("shot and sim-prep refuse macOS, which has no simulator", arguments: [AppRunCommand.shot, .simPrep])
    func macRefusalLine(command: AppRunCommand) {
        // Given/When: the command asked for the Mac.
        let refusal = #expect(throws: PlatformSupportError.self) {
            try Platform.macOS.requireSupport(of: command)
        }

        // Then: the line names the command and the reason, before anything is built.
        #expect(refusal?.description == "\(command.rawValue) does not support macos (macOS has no simulator)")
    }

    @Test("every release command takes tvOS", arguments: ["archive", "export", "validate", "upload", "status", "--platforms"])
    func tvIsReleased(command: String) throws {
        // Given/When/Then: the command, as it names itself, asked for the TV, refuses nothing.
        try Platform.tvOS.requireReleasable(by: command)
    }

    @Test("crashes and sim-logs refuse tvOS, each with what it would need", arguments: [
        (AppRunCommand.crashes,
         "crashes does not support tvos (it needs a crash reader known to find a tvOS simulator's reports)"),
        (.simLogs,
         "sim-logs does not support tvos (it needs to know the process name a tvOS app logs under)")
    ])
    func tvRefusalLine(command: AppRunCommand, line: String) {
        // Given/When: the command asked for the TV.
        let refusal = #expect(throws: PlatformSupportError.self) {
            try Platform.tvOS.requireSupport(of: command)
        }

        // Then: the line names the command, the platform and that command's own reason.
        #expect(refusal?.description == line)
    }

    @Test("a release command and every run command refuse watchOS with one line naming the command",
          arguments: ["archive"] + AppRunCommand.allCases.map(\.rawValue))
    func refusalLine(command: String) throws {
        // Given/When: the command, as it names itself, asked for the watch.
        let refusal = #expect(throws: PlatformSupportError.self) {
            if let run = AppRunCommand(rawValue: command) {
                try Platform.watchOS.requireSupport(of: run)
            } else {
                try Platform.watchOS.requireReleasable(by: command)
            }
        }

        // Then: the line says what watchOS is, the command, and why.
        #expect(refusal?.description
            == "watchos is a test-and-build platform; \(command) does not support it (a watch app ships inside its iOS app)")
        try Platform.iOS.requireReleasable(by: command)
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
