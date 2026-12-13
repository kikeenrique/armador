//
//  BuildInvocationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("BuildInvocation")
struct BuildInvocationTests {
    @Test("assembles the tuist xcodebuild arguments: the action, --verbose, then the workspace-pinned rest")
    func tuistArguments() {
        // Given: a scheme, a macOS destination and the repository's workspace.
        let invocation = BuildInvocation(
            scheme: "ModuleCoreKit",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
        )

        // When/Then: --verbose sits right after the action, where the test side puts it, and the
        // arguments pin the workspace explicitly.
        #expect(invocation.tuistArguments == [
            "xcodebuild", "build", "--verbose",
            "-scheme", "ModuleCoreKit",
            "-destination", "platform=macOS,arch=arm64",
            "-workspace", "/repo/ExampleApp.xcworkspace"
        ])
    }

    @Test("xcsift reads raw xcodebuild output on every route: no --xcbeautify, warnings and errors gated")
    func xcsiftArguments() {
        // Given/When/Then: the flags every build, run and shot passes, verbatim.
        #expect(BuildInvocation.xcsiftArguments == ["-w", "-W", "-E", "-f", "toon", "-q"])
        #expect(!BuildInvocation.xcsiftArguments.contains("--xcbeautify"), "both routes feed raw output")
    }

    @Test("Tuist's only option on the build is --verbose, which bypasses its xcbeautify formatter")
    func tuistOptions() {
        // Given/When/Then: no other Tuist flag rides along.
        #expect(BuildInvocation.tuistOptions == ["--verbose"])
    }
}
