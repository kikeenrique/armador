//
//  BuildDestinationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("BuildDestination")
struct BuildDestinationTests {
    /// One case of the macOS fallback: the environment, the host's architecture, the destination expected.
    struct MacFallbackCase: Sendable {
        let environment: [String: String]
        let architecture: String
        let expected: String
    }

    @Test("only macOS reads its destination from a mise [env] variable")
    func environmentVariables() {
        // Given/When: each platform's variable. Then: macOS has one; the simulators have none.
        #expect(BuildDestination.environmentVariable(for: .macOS) == "DEST_MACOS")
        #expect(BuildDestination.environmentVariable(for: .iOS) == nil)
        #expect(BuildDestination.environmentVariable(for: .visionOS) == nil)
        #expect(BuildDestination.environmentVariable(for: .watchOS) == nil)
        #expect(BuildDestination.environmentVariable(for: .tvOS) == nil)
    }

    @Test("a tvOS destination is the tvOS Simulator form, by UDID, and is refused without one")
    func tvDestination() throws {
        // Given: the TV's resolved UDID.
        let udid = "0A0B0C0D-1111-2222-3333-444455556666"
        // When: resolving tvOS. Then: the UDID form under the tvOS Simulator platform.
        #expect(try BuildDestination.resolve(.tvOS, simulatorUDID: udid, environment: [:])
            == "platform=tvOS Simulator,id=\(udid)")
        #expect(throws: BuildDestinationError.unresolvedSimulator(platform: "tvos")) {
            try BuildDestination.resolve(.tvOS, simulatorUDID: nil, environment: [:])
        }
    }

    @Test("a watch destination is the watchOS Simulator form, by UDID")
    func watchDestination() throws {
        // Given: the watch's resolved UDID.
        let udid = "0A0B0C0D-1111-2222-3333-444455556666"
        // When: resolving watchOS. Then: the UDID form under the watchOS Simulator platform.
        #expect(try BuildDestination.resolve(.watchOS, simulatorUDID: udid, environment: [:])
            == "platform=watchOS Simulator,id=\(udid)")
    }

    /// `id=<udid>` and no `name=`, so two devices sharing a name never make xcodebuild ambiguous; no
    /// `OS=` either, because the UDID already identifies the runtime.
    @Test("a simulator destination addresses the device by UDID, not by name")
    func simulatorDestinations() {
        // Given: a UDID.
        let udid = "3C1B3FB9-1111-2222-3333-444455556666"
        // When/Then: each simulator platform composes the UDID form; macOS has no simulator form.
        #expect(BuildDestination.simulatorDestination(for: .iOS, udid: udid)
            == "platform=iOS Simulator,id=\(udid)")
        #expect(BuildDestination.simulatorDestination(for: .visionOS, udid: udid)
            == "platform=visionOS Simulator,id=\(udid)")
        #expect(BuildDestination.simulatorDestination(for: .macOS, udid: udid) == nil)
    }

    @Test("resolve composes the UDID form for iOS and visionOS, ignoring the environment")
    func resolvesSimulatorsFromUDID() throws {
        // Given: a resolved UDID and a stale name-based DEST_IOS in the environment.
        let udid = "03F7F2F7-AAAA-BBBB-CCCC-DDDDEEEEFFFF"
        let stale = ["DEST_IOS": "platform=iOS Simulator,name=iPhone 17 Pro (clone),OS=26.5"]
        // When: resolving iOS and visionOS.
        let ios = try BuildDestination.resolve(.iOS, simulatorUDID: udid, environment: stale)
        // Then: both are the UDID form; the stale variable is ignored.
        #expect(ios == "platform=iOS Simulator,id=\(udid)")

        let visionOS = try BuildDestination.resolve(.visionOS, simulatorUDID: udid, environment: [:])
        #expect(visionOS == "platform=visionOS Simulator,id=\(udid)")
    }

    @Test("macOS is unchanged — still DEST_MACOS from the environment, UDID irrelevant")
    func resolvesMacOSFromEnvironment() throws {
        // Given: DEST_MACOS in the environment.
        let environment = ["DEST_MACOS": "platform=macOS,arch=arm64"]
        // When/Then: macOS resolves to it with or without a UDID.
        #expect(try BuildDestination.resolve(.macOS, simulatorUDID: nil, environment: environment)
            == "platform=macOS,arch=arm64")
        #expect(try BuildDestination.resolve(.macOS,
                                             simulatorUDID: "IGNORED",
                                             environment: environment) == "platform=macOS,arch=arm64")
    }

    @Test("a missing or empty DEST_MACOS falls back to the host Mac's architecture", arguments: [
        MacFallbackCase(environment: [:], architecture: "arm64", expected: "platform=macOS,arch=arm64"),
        MacFallbackCase(environment: ["DEST_MACOS": ""], architecture: "x86_64", expected: "platform=macOS,arch=x86_64")
    ])
    func missingDefaults(fallback: MacFallbackCase) throws {
        // Given: no usable DEST_MACOS on a host of `architecture`. When: resolving macOS.
        let destination = try BuildDestination.resolve(.macOS,
                                                       simulatorUDID: nil,
                                                       environment: fallback.environment,
                                                       hostArchitecture: fallback.architecture)

        // Then: the host's own destination.
        #expect(destination == fallback.expected)
    }

    @Test("the host architecture is one a macOS destination names")
    func hostArchitecture() {
        // Given / When / Then: arm64 or x86_64, and the default carries it.
        #expect(["arm64", "x86_64"].contains(BuildDestination.hostArchitecture))
        #expect(BuildDestination.defaultMacDestination() == "platform=macOS,arch=\(BuildDestination.hostArchitecture)")
    }

    @Test("a simulator platform without a resolved UDID throws instead of falling back to a name")
    func unresolvedSimulatorThrows() {
        // Given: no UDID, once with a name-based DEST_IOS available.
        // When/Then: both simulator platforms throw rather than use the name.
        #expect(throws: BuildDestinationError.unresolvedSimulator(platform: "ios")) {
            try BuildDestination.resolve(.iOS,
                                         simulatorUDID: nil,
                                         environment: ["DEST_IOS": "platform=iOS Simulator,name=x"])
        }
        #expect(throws: BuildDestinationError.unresolvedSimulator(platform: "visionos")) {
            try BuildDestination.resolve(.visionOS, simulatorUDID: nil, environment: [:])
        }
    }

    @Test("--generic-device builds any device of a simulator platform: generic/platform=<OS>")
    func genericDeviceDestinations() throws {
        // Given/When: the generic destination of each platform built on a simulator.
        // Then: the device form of each, which names no simulator and no UDID.
        #expect(try BuildDestination.genericDeviceDestination(for: .iOS) == "generic/platform=iOS")
        #expect(try BuildDestination.genericDeviceDestination(for: .watchOS) == "generic/platform=watchOS")
        #expect(try BuildDestination.genericDeviceDestination(for: .visionOS) == "generic/platform=visionOS")
        #expect(try BuildDestination.genericDeviceDestination(for: .tvOS) == "generic/platform=tvOS")
    }

    @Test("--generic-device is refused for macOS, in one line that says the Mac build already is one")
    func genericDeviceRefusedOnMac() {
        // Given: macOS, whose build already targets the Mac.
        // When/Then: asking for its generic device throws the refusal.
        #expect(throws: BuildDestinationError.noGenericDevice(platform: "macos")) {
            try BuildDestination.genericDeviceDestination(for: .macOS)
        }
        let message = BuildDestinationError.noGenericDevice(platform: "macos").description
        #expect(message.contains("--generic-device"))
        #expect(!message.contains("\n"))
    }

    @Test("the error messages point at mise.toml and at SimulatorEnsure")
    func errorMessages() {
        // Given/When: both errors' descriptions.
        let missing = BuildDestinationError.missing(variable: "DEST_MACOS").description
        // Then: each names its subject and where to fix it.
        #expect(missing.contains("DEST_MACOS"))
        #expect(missing.contains("mise.toml"))

        let unresolved = BuildDestinationError.unresolvedSimulator(platform: "ios").description
        #expect(unresolved.contains("ios"))
        #expect(unresolved.contains("SimulatorEnsure"))
    }
}
