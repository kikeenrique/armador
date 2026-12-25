//
//  ReleaseHookOutcomeTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("ReleaseHook outcome")
struct ReleaseHookOutcomeTests {
    @Test("a hook that ran says so, with its platform when it runs per platform")
    func passed() {
        // Given / When: the audit passed on iOS, and the upload check passed once for all platforms.
        let audit = ReleaseHook.outcomeLine(task: ReleaseHook.archiveAuditTask, outcome: .passed, platform: .iOS)
        let check = ReleaseHook.outcomeLine(task: ReleaseHook.uploadCheckTask, outcome: .passed)

        // Then: each line names the task and its result.
        #expect(audit == "✓ release-archive-audit ios: the app's task ran and passed")
        #expect(check == "✓ release-upload-check: the app's task ran and passed")
    }

    @Test("an app without the task reads that nothing was checked")
    func undefined() {
        // Given / When: the app defines no upload check.
        let line = ReleaseHook.outcomeLine(task: ReleaseHook.uploadCheckTask, outcome: .undefined)

        // Then: the line says armador looked and found none.
        #expect(line == "↷ release-upload-check: the app defines no such task, so nothing was checked")
    }

    @Test("a skipped hook names the flag that skipped it")
    func skipped() {
        // Given / When: the command line skipped the upload check.
        let line = ReleaseHook.outcomeLine(task: ReleaseHook.uploadCheckTask, outcome: .skipped(flag: "--skip-upload-check"))

        // Then: the line names the flag.
        #expect(line == "⚠︎ release-upload-check: the app's task was SKIPPED (--skip-upload-check), so nothing was checked")
    }
}
