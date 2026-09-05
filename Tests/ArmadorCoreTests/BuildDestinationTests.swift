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
    @Test("only macOS reads its destination from a mise [env] variable")
    func environmentVariables() {
        #expect(BuildDestination.environmentVariable(for: .macOS) == "DEST_MACOS")
        #expect(BuildDestination.environmentVariable(for: .iOS) == nil)
        #expect(BuildDestination.environmentVariable(for: .visionOS) == nil)
    }

    /// The point of TC-55: `id=<udid>` and no `name=`, so two devices sharing a name can never make
    /// xcodebuild ambiguous. No `OS=` either — the UDID already identifies the runtime.
    @Test("a simulator destination addresses the device by UDID, not by name")
    func simulatorDestinations() {
        let udid = "3C1B3FB9-1111-2222-3333-444455556666"
        #expect(BuildDestination.simulatorDestination(for: .iOS, udid: udid)
            == "platform=iOS Simulator,id=\(udid)")
        #expect(BuildDestination.simulatorDestination(for: .visionOS, udid: udid)
            == "platform=visionOS Simulator,id=\(udid)")
        #expect(BuildDestination.simulatorDestination(for: .macOS, udid: udid) == nil)
    }

    @Test("resolve composes the UDID form for iOS and visionOS, ignoring the environment")
    func resolvesSimulatorsFromUDID() throws {
        let udid = "03F7F2F7-AAAA-BBBB-CCCC-DDDDEEEEFFFF"
        let stale = ["DEST_IOS": "platform=iOS Simulator,name=iPhone 17 Pro (clone),OS=26.5"]
        let ios = try BuildDestination.resolve(.iOS, simulatorUDID: udid, environment: stale)
        #expect(ios == "platform=iOS Simulator,id=\(udid)")

        let visionOS = try BuildDestination.resolve(.visionOS, simulatorUDID: udid, environment: [:])
        #expect(visionOS == "platform=visionOS Simulator,id=\(udid)")
    }

    @Test("macOS is unchanged — still DEST_MACOS from the environment, UDID irrelevant")
    func resolvesMacOSFromEnvironment() throws {
        let environment = ["DEST_MACOS": "platform=macOS,arch=arm64"]
        #expect(try BuildDestination.resolve(.macOS, simulatorUDID: nil, environment: environment)
            == "platform=macOS,arch=arm64")
        #expect(try BuildDestination.resolve(.macOS,
                                             simulatorUDID: "IGNORED",
                                             environment: environment) == "platform=macOS,arch=arm64")
    }

    @Test("a missing DEST_MACOS throws, naming the variable")
    func missingThrows() {
        #expect(throws: BuildDestinationError.missing(variable: "DEST_MACOS")) {
            try BuildDestination.resolve(.macOS, simulatorUDID: nil, environment: [:])
        }
    }

    @Test("an empty DEST_MACOS is treated as missing")
    func emptyThrows() {
        #expect(throws: BuildDestinationError.missing(variable: "DEST_MACOS")) {
            try BuildDestination.resolve(.macOS, simulatorUDID: nil, environment: ["DEST_MACOS": ""])
        }
    }

    @Test("a simulator platform without a resolved UDID throws instead of falling back to a name")
    func unresolvedSimulatorThrows() {
        #expect(throws: BuildDestinationError.unresolvedSimulator(platform: "ios")) {
            try BuildDestination.resolve(.iOS,
                                         simulatorUDID: nil,
                                         environment: ["DEST_IOS": "platform=iOS Simulator,name=x"])
        }
        #expect(throws: BuildDestinationError.unresolvedSimulator(platform: "visionos")) {
            try BuildDestination.resolve(.visionOS, simulatorUDID: nil, environment: [:])
        }
    }

    @Test("the error messages point at mise.toml and at SimulatorEnsure")
    func errorMessages() {
        let missing = BuildDestinationError.missing(variable: "DEST_MACOS").description
        #expect(missing.contains("DEST_MACOS"))
        #expect(missing.contains("mise.toml"))

        let unresolved = BuildDestinationError.unresolvedSimulator(platform: "ios").description
        #expect(unresolved.contains("ios"))
        #expect(unresolved.contains("SimulatorEnsure"))
    }
}
