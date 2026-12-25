//
//  ReleaseHookEnvironmentTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("ReleaseHook — the variables a hook gets, and the line a lone archive ends with")
struct ReleaseHookEnvironmentTests {
    private let version = ReleaseVersion(marketing: "2026.07.100", build: "2607161430")

    @Test("the archive audit is told the archive, the platform, the scheme and the version")
    func archiveAudit() {
        // Given: the archive armador has just written.
        let archive = URL(fileURLWithPath: "/archives/2026-07-16/Example-ios-2607161430.xcarchive")

        // When: the audit's variables are built.
        let variables = ReleaseHookEnvironment.archiveAudit(archive: archive,
                                                            platform: .iOS,
                                                            scheme: "Example",
                                                            version: version)

        // Then: all five, the archive by its path.
        #expect(variables == [
            "ARMADOR_ARCHIVE_PATH": "/archives/2026-07-16/Example-ios-2607161430.xcarchive",
            "ARMADOR_PLATFORM": "ios",
            "ARMADOR_SCHEME": "Example",
            "ARMADOR_MARKETING_VERSION": "2026.07.100",
            "ARMADOR_BUILD_NUMBER": "2607161430"
        ])
    }

    @Test("the upload check of one staged platform gets the platform, the build and its marketing version")
    func uploadCheckOnePlatform() {
        // Given / When: one platform staged under the recorded build.
        let variables = ReleaseHookEnvironment.uploadCheck(platforms: [.iOS],
                                                           scheme: "Example",
                                                           builds: ["2607161430"],
                                                           recorded: version)

        // Then: every variable but the archive path.
        #expect(variables == [
            "ARMADOR_PLATFORM": "ios",
            "ARMADOR_SCHEME": "Example",
            "ARMADOR_MARKETING_VERSION": "2026.07.100",
            "ARMADOR_BUILD_NUMBER": "2607161430"
        ])
    }

    @Test("the upload check of several platforms, or of builds that differ, gets only what holds for all")
    func uploadCheckPartial() {
        // Given / When: two platforms from one build, then from two, then an unstaged artifact.
        let one = ReleaseHookEnvironment.uploadCheck(platforms: [.iOS, .macOS],
                                                     scheme: "Example",
                                                     builds: ["2607161430", "2607161430"],
                                                     recorded: nil)
        let two = ReleaseHookEnvironment.uploadCheck(platforms: [.iOS, .macOS],
                                                     scheme: "Example",
                                                     builds: ["2607161430", "2607170900"],
                                                     recorded: version)
        let unstaged = ReleaseHookEnvironment.uploadCheck(platforms: [.iOS],
                                                          scheme: "Example",
                                                          builds: [],
                                                          recorded: version)

        // Then: no platform for several, no marketing version without its record, no build when unknown.
        #expect(one == ["ARMADOR_SCHEME": "Example", "ARMADOR_BUILD_NUMBER": "2607161430"])
        #expect(two == ["ARMADOR_SCHEME": "Example"])
        #expect(unstaged == ["ARMADOR_SCHEME": "Example", "ARMADOR_PLATFORM": "ios"])
    }

    @Test("a lone archive of an app with the audit ends saying it has not run and how to run it")
    func pendingAuditAlone() throws {
        // Given: an app that defines the archive audit.
        let audit = try #require(ReleaseHook(task: ReleaseHook.archiveAuditTask, tasks: ["release-archive-audit"]))

        // When: the line is decided for a lone archive.
        let line = ReleaseHook.pendingAuditLine(platform: .iOS, audit: audit, fromReleaseAll: false)

        // Then: the command to run, and that release-all runs it.
        #expect(line == "⚠︎ release-archive-audit has not run on this archive: mise run release-archive-audit ios "
            + "(release-all runs it by itself)")
    }

    @Test("a lone archive of an app without the audit says there is none; release-all's archive says nothing")
    func pendingAuditWithoutOne() throws {
        // Given: an app with the audit, and one without.
        let audit = try #require(ReleaseHook(task: ReleaseHook.archiveAuditTask, tasks: ["release-archive-audit"]))

        // When / Then: release-all says itself what became of the audit; alone, archive says there is none.
        #expect(ReleaseHook.pendingAuditLine(platform: .macOS, audit: audit, fromReleaseAll: true) == nil)
        #expect(ReleaseHook.pendingAuditLine(platform: .macOS, audit: nil, fromReleaseAll: true) == nil)
        #expect(ReleaseHook.pendingAuditLine(platform: .macOS, audit: nil, fromReleaseAll: false)
            == "↷ release-archive-audit macos: the app defines no such task, so nothing was checked")
    }
}
