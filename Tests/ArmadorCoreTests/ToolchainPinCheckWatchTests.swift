//
//  ToolchainPinCheckWatchTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("ToolchainPinCheck — runtimes with a pin of their own")
struct ToolchainPinCheckWatchTests {
    private static let watchPin = ToolchainPinCheck.OwnRuntimePin(heading: "watchOS", variable: "SIM_OS_VERSION_WATCHOS")

    @Test("only watchOS has a runtime pin of its own")
    func ownPins() {
        // Given/When/Then: an app on every platform needs the watch pin alone; one without the watch none.
        #expect(ToolchainPinCheck.ownRuntimePins(for: Platform.allCases) == [Self.watchPin])
        #expect(ToolchainPinCheck.ownRuntimePins(for: [.iOS, .macOS, .visionOS]).isEmpty)
    }

    @Test("a set watch pin with its runtime installed is no failure")
    func agrees() {
        // Given/When: SIM_OS_VERSION_WATCHOS set and its runtime installed. Then: nothing to report.
        #expect(ToolchainPinCheck.ownRuntimeFailure(pin: Self.watchPin, version: "12.5", installed: true, xcodeVersion: "26.6")
            == nil)
    }

    @Test("a missing watch pin is a failure naming the variable; SIM_OS_VERSION does not stand in", arguments: [nil, ""])
    func missing(version: String?) throws {
        // Given/When: the app tests on watchOS but SIM_OS_VERSION_WATCHOS is unset or empty.
        let failure = try #require(ToolchainPinCheck.ownRuntimeFailure(pin: Self.watchPin,
                                                                       version: version,
                                                                       installed: false,
                                                                       xcodeVersion: "26.6"))

        // Then: a stop line that names the variable and says the shared pin is not used.
        #expect(failure.subject == "watchOS runtime pin")
        #expect(failure.message.hasPrefix("SIM_OS_VERSION_WATCHOS is not set, but the app tests on watchOS."))
        #expect(failure.message.contains("SIM_OS_VERSION does not stand in"))
    }

    @Test("a watch pin whose runtime is not installed names both values")
    func notInstalled() throws {
        // Given/When: the pin is set, but no watchOS runtime at that version is installed.
        let failure = try #require(ToolchainPinCheck.ownRuntimeFailure(pin: Self.watchPin,
                                                                       version: "12.5",
                                                                       installed: false,
                                                                       xcodeVersion: "26.6"))

        // Then: the line names the variable, its value and the Xcode.
        #expect(failure.subject == "watchOS simulator runtime")
        #expect(failure.message.hasPrefix(
            "SIM_OS_VERSION_WATCHOS pins 12.5, but Xcode 26.6 has no watchOS runtime at that version installed."
        ))
    }
}
