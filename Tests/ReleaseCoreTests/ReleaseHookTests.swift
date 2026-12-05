//
//  ReleaseHookTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("ReleaseHook")
struct ReleaseHookTests {
    @Test("an unset or blank variable means the app has no such step")
    func unsetIsNoHook() {
        #expect(ReleaseHook(environmentValue: nil) == nil)
        #expect(ReleaseHook(environmentValue: "") == nil)
        #expect(ReleaseHook(environmentValue: "  ") == nil)
        #expect(ReleaseHook(variable: ReleaseHook.archiveAuditVariable, environment: [:]) == nil)
    }

    @Test("the value is a mise task and its fixed arguments; the caller's come last")
    func taskAndArguments() throws {
        // Given: a task with one fixed argument, read from the environment.
        let environment = [ReleaseHook.uploadCheckVariable: "schema-check  production"]
        let hook = try #require(ReleaseHook(variable: ReleaseHook.uploadCheckVariable, environment: environment))
        // Then: mise runs the task with it, and with what the caller appends.
        #expect(hook.words == ["schema-check", "production"])
        #expect(hook.miseArguments() == ["run", "schema-check", "production"])
        #expect(hook.miseArguments(appending: ["ios"]) == ["run", "schema-check", "production", "ios"])
    }
}
