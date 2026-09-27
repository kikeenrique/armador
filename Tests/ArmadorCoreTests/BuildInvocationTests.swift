//
//  BuildInvocationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("BuildInvocation")
struct BuildInvocationTests {
    @Test("assembles the tuist xcodebuild arguments with the workspace pinned")
    func tuistArguments() {
        // Given: a scheme, a macOS destination and the repository's workspace.
        let invocation = BuildInvocation(
            scheme: "ModuleCoreKit",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
        )

        // When / Then: the arguments pin the workspace explicitly.
        #expect(invocation.tuistArguments == [
            "xcodebuild", "build",
            "-scheme", "ModuleCoreKit",
            "-destination", "platform=macOS,arch=arm64",
            "-workspace", "/repo/ExampleApp.xcworkspace"
        ])
    }

    @Test("xcsift flags match the shared build-task contract")
    func xcsiftArguments() {
        // Given / When / Then: the flags every build/run/shot task passes, verbatim.
        #expect(BuildInvocation.xcsiftArguments == ["--xcbeautify", "-w", "-W", "-E", "-f", "toon", "-q"])
    }

    @Test("The tuist producer runs without GITHUB_ACTIONS and keeps every other variable (TC-103)")
    func producerEnvironmentDropsGitHubActions() {
        // Given: a GitHub runner's environment — the renderer switch, the run id and the Tuist token.
        let runner = [
            "GITHUB_ACTIONS": "true",
            "GITHUB_RUN_ID": "1",
            "TUIST_TOKEN": "<token>",
            "PATH": "/usr/bin"
        ]

        // When: the producer environment is derived from it.
        let producer = BuildInvocation.producerEnvironment(from: runner)

        // Then: only the renderer switch is gone — removed, not set to a falsy value.
        #expect(producer["GITHUB_ACTIONS"] == nil, "Tuist must pick xcbeautify's terminal renderer")
        #expect(producer == ["GITHUB_RUN_ID": "1", "TUIST_TOKEN": "<token>", "PATH": "/usr/bin"])
    }

    @Test("The removed set is GITHUB_ACTIONS alone")
    func producerRemovedVariables() {
        // Given / When / Then: nothing else is stripped from the build's producer.
        #expect(BuildInvocation.producerRemovedVariables == ["GITHUB_ACTIONS"])
    }
}
