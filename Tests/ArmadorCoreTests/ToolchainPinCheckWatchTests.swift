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
    private static let tvPin = ToolchainPinCheck.OwnRuntimePin(heading: "tvOS", variable: "SIM_OS_VERSION_TVOS")

    @Test("watchOS and tvOS have a runtime pin of their own; an app without them needs neither")
    func ownPins() {
        // Given/When/Then: an app on every platform needs both pins; one with a TV the TV's alone; one
        // without either none, so `machine` asks it for no tvOS runtime.
        #expect(ToolchainPinCheck.ownRuntimePins(for: Platform.allCases) == [Self.watchPin, Self.tvPin])
        #expect(ToolchainPinCheck.ownRuntimePins(for: [.iOS, .tvOS]) == [Self.tvPin])
        #expect(ToolchainPinCheck.ownRuntimePins(for: [.iOS, .macOS, .visionOS]).isEmpty)
    }

    @Test("a missing or uninstalled tvOS runtime pin is a failure naming the variable")
    func tvFailures() throws {
        // Given/When: SIM_OS_VERSION_TVOS unset, then set with no such runtime installed.
        let missing = try #require(ToolchainPinCheck.ownRuntimeFailure(pin: Self.tvPin,
                                                                       version: nil,
                                                                       installed: false,
                                                                       xcodeVersion: "26.6"))
        let absent = try #require(ToolchainPinCheck.ownRuntimeFailure(pin: Self.tvPin,
                                                                      version: "26.4",
                                                                      installed: false,
                                                                      xcodeVersion: "26.6"))

        // Then: each line names the variable, and the shared pin does not stand in.
        #expect(missing.subject == "tvOS runtime pin")
        #expect(missing.message.hasPrefix("SIM_OS_VERSION_TVOS is not set, but the app tests on tvOS."))
        #expect(missing.message.contains("SIM_OS_VERSION does not stand in"))
        #expect(absent.subject == "tvOS simulator runtime")
        #expect(absent.message.hasPrefix(
            "SIM_OS_VERSION_TVOS pins 26.4, but Xcode 26.6 has no tvOS runtime at that version installed."
        ))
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
