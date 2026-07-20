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
        let invocation = BuildInvocation(
            scheme: "ModuleCoreKit",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
        )
        #expect(invocation.tuistArguments == [
            "xcodebuild", "build",
            "-scheme", "ModuleCoreKit",
            "-destination", "platform=macOS,arch=arm64",
            "-workspace", "/repo/ExampleApp.xcworkspace"
        ])
    }

    @Test("xcsift flags match the shared build-task contract")
    func xcsiftArguments() {
        #expect(BuildInvocation.xcsiftArguments == ["--xcbeautify", "-w", "-W", "-E", "-f", "toon", "-q"])
    }
}
