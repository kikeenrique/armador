//
//  BuildDestinationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("BuildDestination")
struct BuildDestinationTests {
    @Test("each platform maps to its mise [env] variable")
    func environmentVariables() {
        #expect(BuildDestination.environmentVariable(for: .iOS) == "DEST_IOS")
        #expect(BuildDestination.environmentVariable(for: .macOS) == "DEST_MACOS")
        #expect(BuildDestination.environmentVariable(for: .visionOS) == "DEST_VISIONOS")
    }

    @Test("resolves the destination string from the environment")
    func resolves() throws {
        let environment = ["DEST_IOS": "platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5"]
        let destination = try BuildDestination.resolve(.iOS, environment: environment)
        #expect(destination == "platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5")
    }

    @Test("a missing variable throws, naming the variable")
    func missingThrows() {
        #expect(throws: BuildDestinationError.missing(variable: "DEST_MACOS")) {
            try BuildDestination.resolve(.macOS, environment: [:])
        }
    }

    @Test("an empty variable is treated as missing")
    func emptyThrows() {
        #expect(throws: BuildDestinationError.missing(variable: "DEST_VISIONOS")) {
            try BuildDestination.resolve(.visionOS, environment: ["DEST_VISIONOS": ""])
        }
    }

    @Test("the error message points at mise.toml")
    func errorMessage() {
        let message = BuildDestinationError.missing(variable: "DEST_IOS").description
        #expect(message.contains("DEST_IOS"))
        #expect(message.contains("mise.toml"))
    }
}
