//
//  ReleaseHookTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("ReleaseHook")
struct ReleaseHookTests {
    @Test("an app without the task has no such step")
    func absentTaskIsNoHook() {
        // Given / When / Then: task lists without the hook's name.
        #expect(ReleaseHook(task: ReleaseHook.archiveAuditTask, tasks: []) == nil)
        #expect(ReleaseHook(task: ReleaseHook.uploadCheckTask, tasks: ["build", "release-archive-audit"]) == nil)
    }

    @Test("the hooks are tasks of a fixed name; mise runs them with the caller's arguments last")
    func taskAndArguments() throws {
        // Given: an app that defines both tasks.
        let tasks = ["build", "release-archive-audit", "release-upload-check"]

        // When: each hook is looked up.
        let audit = try #require(ReleaseHook(task: ReleaseHook.archiveAuditTask, tasks: tasks))
        let check = try #require(ReleaseHook(task: ReleaseHook.uploadCheckTask, tasks: tasks))

        // Then: mise runs the task, with what the caller appends.
        #expect(check.miseArguments() == ["run", "release-upload-check"])
        #expect(audit.miseArguments(appending: ["ios"]) == ["run", "release-archive-audit", "ios"])
    }
}
