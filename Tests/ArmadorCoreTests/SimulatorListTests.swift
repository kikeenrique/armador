//
//  SimulatorListTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("SimulatorTarget from [env]")
struct TargetTests {
    private let environment = [
        "SIM_DEVICE_IOS": "iPhone 17 Pro (exampleapp-4-fourth)",
        "SIM_DEVICE_TYPE_IOS": "iPhone 17 Pro",
        "SIM_DEVICE_VISIONOS": "Apple Vision Pro (exampleapp-4-fourth)",
        "SIM_DEVICE_TYPE_VISIONOS": "Apple Vision Pro",
        "SIM_OS_VERSION": "26.5"
    ]

    @Test("gathers name, model, heading and pinned runtime")
    func resolves() throws {
        // Given/When: the iOS target read from a complete `[env]`.
        let target = try SimulatorList.target(for: .iOS, environment: environment)
        // Then: every field comes from its variable.
        #expect(target == SimulatorTarget(device: "iPhone 17 Pro (exampleapp-4-fourth)",
                                          deviceType: "iPhone 17 Pro",
                                          heading: "iOS",
                                          osVersion: "26.5"))
    }

    @Test("macOS has no simulator")
    func macOS() {
        // Given/When/Then: asking for a macOS target throws.
        #expect(throws: SimulatorTargetError.noSimulator(platform: "macos")) {
            try SimulatorList.target(for: .macOS, environment: environment)
        }
    }

    @Test("a missing or empty variable names itself in the error")
    func missingVariable() {
        // Given/When/Then: an empty and an absent variable each throw an error naming that variable.
        #expect(throws: BuildDestinationError.missing(variable: "SIM_DEVICE_TYPE_VISIONOS")) {
            try SimulatorList.target(for: .visionOS,
                                     environment: environment.merging(["SIM_DEVICE_TYPE_VISIONOS": ""]) { _, new in new })
        }
        #expect(throws: BuildDestinationError.missing(variable: "SIM_OS_VERSION")) {
            try SimulatorList.target(for: .iOS,
                                     environment: environment.filter { $0.key != "SIM_OS_VERSION" })
        }
    }

    @Test("the watch reads its own variables and its own runtime pin")
    func watch() throws {
        // Given: an `[env]` with the watch's device, model and runtime pin beside the shared pin.
        let watchEnvironment = environment.merging([
            "SIM_DEVICE_WATCHOS": "Apple Watch Series 11 (46mm) (exampleapp-4-fourth)",
            "SIM_DEVICE_TYPE_WATCHOS": "Apple Watch Series 11 (46mm)",
            "SIM_OS_VERSION_WATCHOS": "12.5"
        ]) { _, new in new }

        // When: the watchOS target is read.
        let target = try SimulatorList.target(for: .watchOS, environment: watchEnvironment)

        // Then: the watch's runtime is its own pin, never SIM_OS_VERSION, and the variable is named.
        #expect(target == SimulatorTarget(device: "Apple Watch Series 11 (46mm) (exampleapp-4-fourth)",
                                          deviceType: "Apple Watch Series 11 (46mm)",
                                          heading: "watchOS",
                                          osVersion: "12.5",
                                          runtimeVariable: "SIM_OS_VERSION_WATCHOS"))
    }

    @Test("a missing watch runtime pin stops with a line naming it; SIM_OS_VERSION does not stand in")
    func watchPinMissing() {
        // Given: the watch's device variables and the shared pin, but no SIM_OS_VERSION_WATCHOS.
        let watchEnvironment = environment.merging([
            "SIM_DEVICE_WATCHOS": "Apple Watch Series 11 (46mm) (exampleapp-4-fourth)",
            "SIM_DEVICE_TYPE_WATCHOS": "Apple Watch Series 11 (46mm)"
        ]) { _, new in new }

        // When/Then: the read throws the watch pin's own error, whose line names the variable.
        let expected = BuildDestinationError.missingRuntimePin(variable: "SIM_OS_VERSION_WATCHOS", heading: "watchOS")
        #expect(throws: expected) {
            try SimulatorList.target(for: .watchOS, environment: watchEnvironment)
        }
        #expect(expected.description.hasPrefix("SIM_OS_VERSION_WATCHOS is not set"))
        #expect(expected.description.contains("SIM_OS_VERSION does not stand in"))
    }

    @Test("the TV reads its own variables and its own runtime pin, which SIM_OS_VERSION never replaces")
    func television() throws {
        // Given: an `[env]` with the TV's device and model beside the shared pin, without its runtime pin.
        let unpinned = environment.merging([
            "SIM_DEVICE_TVOS": "Apple TV 4K (3rd generation) (exampleapp-4-fourth)",
            "SIM_DEVICE_TYPE_TVOS": "Apple TV 4K (3rd generation)"
        ]) { _, new in new }

        // When/Then: the read stops, naming the variable.
        let expected = BuildDestinationError.missingRuntimePin(variable: "SIM_OS_VERSION_TVOS", heading: "tvOS")
        #expect(throws: expected) {
            try SimulatorList.target(for: .tvOS, environment: unpinned)
        }
        #expect(expected.description.hasPrefix("SIM_OS_VERSION_TVOS is not set"))

        // When: the pin is set. Then: the target lives on it, not on SIM_OS_VERSION.
        let target = try SimulatorList.target(for: .tvOS,
                                              environment: unpinned.merging(["SIM_OS_VERSION_TVOS": "26.4"]) { _, new in new })
        #expect(target == SimulatorTarget(device: "Apple TV 4K (3rd generation) (exampleapp-4-fourth)",
                                          deviceType: "Apple TV 4K (3rd generation)",
                                          heading: "tvOS",
                                          osVersion: "26.4",
                                          runtimeVariable: "SIM_OS_VERSION_TVOS"))
    }

    @Test("each simulator platform names its variables; macOS names none")
    func variableNames() {
        // Given/When: the variable functions per platform. Then: the watch has its own of each.
        #expect(SimulatorList.deviceEnvironmentVariable(for: .watchOS) == "SIM_DEVICE_WATCHOS")
        #expect(SimulatorList.deviceTypeEnvironmentVariable(for: .watchOS) == "SIM_DEVICE_TYPE_WATCHOS")
        #expect(SimulatorList.runtimeEnvironmentVariable(for: .watchOS) == "SIM_OS_VERSION_WATCHOS")
        #expect(SimulatorList.runtimeEnvironmentVariable(for: .iOS) == "SIM_OS_VERSION")
        #expect(SimulatorList.runtimeEnvironmentVariable(for: .visionOS) == "SIM_OS_VERSION")
        #expect(SimulatorList.runtimeEnvironmentVariable(for: .macOS) == nil)
        #expect(SimulatorList.listHeading(for: .watchOS) == "watchOS")
    }
}

@Suite("simctl identifier lookups (for `simctl create`)")
struct IdentifierTests {
    private let deviceTypes = """
    == Device Types ==
    iPhone 17 (com.apple.CoreSimulator.SimDeviceType.iPhone-17)
    iPhone 17 Pro (com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro)
    iPhone 17 Pro Max (com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max)
    Apple Vision Pro (com.apple.CoreSimulator.SimDeviceType.Apple-Vision-Pro-4K)
    Apple Vision Pro (at 2732x2048) (com.apple.CoreSimulator.SimDeviceType.Apple-Vision-Pro)
    Apple TV 4K (3rd generation) (com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-3rd-generation-4K)
    Apple TV 4K (3rd generation) (at 1080p) (com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-3rd-generation-1080p)
    """

    private let runtimes = """
    == Runtimes ==
    tvOS 26.4 (26.4 - 23L471) - com.apple.CoreSimulator.SimRuntime.tvOS-26-4
    iOS 26.5 (26.5 - 23F77) - com.apple.CoreSimulator.SimRuntime.iOS-26-5
    watchOS 26.5 (26.5 - 23T570) - com.apple.CoreSimulator.SimRuntime.watchOS-26-5
    visionOS 2.5 (2.5 - 22O473) - com.apple.CoreSimulator.SimRuntime.xrOS-2-5
    visionOS 26.5 (26.5 - 23O470) - com.apple.CoreSimulator.SimRuntime.xrOS-26-5
    """

    @Test("device-type name → identifier")
    func deviceType() {
        // Given/When/Then: a listed model name resolves to its identifier.
        #expect(SimulatorList.deviceTypeIdentifier(named: "iPhone 17 Pro", inDeviceTypesOutput: deviceTypes)
            == "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro")
    }

    /// The match is EXACT: `iPhone 17 Pro` must not resolve to `iPhone 17 Pro Max`, and
    /// `Apple Vision Pro` must land on `Apple-Vision-Pro-4K`, not the `(at 2732x2048)` variant —
    /// a different model would change the render the snapshot corpus is pinned to.
    @Test("names that are prefixes of other models don't cross over")
    func exactMatch() {
        // Given/When/Then: each name resolves to its own model only, and a prefix or an unknown name to nil.
        #expect(SimulatorList.deviceTypeIdentifier(named: "Apple Vision Pro", inDeviceTypesOutput: deviceTypes)
            == "com.apple.CoreSimulator.SimDeviceType.Apple-Vision-Pro-4K")
        #expect(SimulatorList.deviceTypeIdentifier(named: "Apple Vision Pro (at 2732x2048)",
                                                   inDeviceTypesOutput: deviceTypes)
                == "com.apple.CoreSimulator.SimDeviceType.Apple-Vision-Pro")
        #expect(SimulatorList.deviceTypeIdentifier(named: "iPhone 17 Pro M", inDeviceTypesOutput: deviceTypes) == nil)
        #expect(SimulatorList.deviceTypeIdentifier(named: "iPhone 42", inDeviceTypesOutput: deviceTypes) == nil)
    }

    @Test("a TV model whose name carries parentheses, and its runtime, resolve to their own identifiers")
    func television() {
        // Given/When/Then: the 4K model does not cross over to its 1080p variant, and the runtime is listed.
        #expect(SimulatorList.deviceTypeIdentifier(named: "Apple TV 4K (3rd generation)", inDeviceTypesOutput: deviceTypes)
            == "com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-3rd-generation-4K")
        #expect(SimulatorList.runtimeIdentifier(heading: "tvOS", osVersion: "26.4", inRuntimesOutput: runtimes)
            == "com.apple.CoreSimulator.SimRuntime.tvOS-26-4")
    }

    /// The runtime identifier is NOT derivable from the heading — visionOS runtimes are `xrOS-*`.
    @Test("heading + pinned version → runtime identifier")
    func runtime() {
        // Given/When/Then: each heading and version resolves to the listed runtime's identifier.
        #expect(SimulatorList.runtimeIdentifier(heading: "iOS", osVersion: "26.5", inRuntimesOutput: runtimes)
            == "com.apple.CoreSimulator.SimRuntime.iOS-26-5")
        #expect(SimulatorList.runtimeIdentifier(heading: "visionOS", osVersion: "26.5", inRuntimesOutput: runtimes)
            == "com.apple.CoreSimulator.SimRuntime.xrOS-26-5")
        #expect(SimulatorList.runtimeIdentifier(heading: "visionOS", osVersion: "2.5", inRuntimesOutput: runtimes)
            == "com.apple.CoreSimulator.SimRuntime.xrOS-2-5")
    }

    @Test("an uninstalled runtime is nil, not a near miss")
    func absentRuntime() {
        // Given/When/Then: an unlisted version and a partial one both resolve to nil.
        #expect(SimulatorList.runtimeIdentifier(heading: "iOS", osVersion: "27.0", inRuntimesOutput: runtimes) == nil)
        #expect(SimulatorList.runtimeIdentifier(heading: "iOS", osVersion: "26", inRuntimesOutput: runtimes) == nil)
    }

    @Test("a version installed twice — one runtime built for a single device family — lists both, in order")
    func runtimeInstalledTwice() {
        // Given: Xcode 27.2's list, a device-family runtime listed before the general one.
        let twice = """
        == Runtimes ==
        iOS 27.2 (27.2 - 24B91016s) - com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4
        iOS 27.2 (27.2 - 24B8117) - com.apple.CoreSimulator.SimRuntime.iOS-27-2
        visionOS 27.2 (27.2 - 24N120) - com.apple.CoreSimulator.SimRuntime.xrOS-27-2
        """

        // When: every identifier for iOS 27.2 is read.
        let identifiers = SimulatorList.runtimeIdentifiers(heading: "iOS", osVersion: "27.2", inRuntimesOutput: twice)

        // Then: both, in listed order, so a create can fall through to the general runtime.
        #expect(identifiers == [
            "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4",
            "com.apple.CoreSimulator.SimRuntime.iOS-27-2"
        ])
    }
}

@Suite("SimulatorList")
struct SimulatorListTests {
    /// The `simctl list devices available` shape: platform+version section headers, devices beneath.
    private let listOutput = """
    == Devices ==
    -- iOS 26.5 --
        iPhone 17 Pro (11111111-2222-3333-4444-555555555555) (Shutdown)
        iPhone Air (99999999-8888-7777-6666-555555555555) (Shutdown)
    -- visionOS 26.5 --
        Apple Vision Pro (AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE) (Booted)
    -- visionOS 27.0 --
        Apple Vision Pro (FFFFFFFF-0000-1111-2222-333333333333) (Shutdown)
    """

    @Test("resolves the device on the PINNED runtime, not a newer same-named one")
    func pinnedRuntime() {
        // Given/When: the device resolved on the pinned visionOS runtime, with a newer one also listed.
        let udid = SimulatorList.udid(ofDevice: "Apple Vision Pro",
                                      heading: "visionOS",
                                      osVersion: "26.5",
                                      inListOutput: listOutput)
        // Then: the pinned runtime's device.
        #expect(udid == "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
    }

    @Test("a device absent from the pinned runtime returns nil")
    func absentDevice() {
        // Given/When: the device resolved on a runtime the list does not carry.
        let udid = SimulatorList.udid(ofDevice: "Apple Vision Pro",
                                      heading: "visionOS",
                                      osVersion: "25.0",
                                      inListOutput: listOutput)
        // Then: nothing is found.
        #expect(udid == nil)
    }

    @Test("device-name matching does not cross sections")
    func sectionScoping() {
        // Given/When: an iOS device resolved in a list that also carries visionOS sections.
        let udid = SimulatorList.udid(ofDevice: "iPhone 17 Pro",
                                      heading: "iOS",
                                      osVersion: "26.5",
                                      inListOutput: listOutput)
        // Then: the iOS section's device.
        #expect(udid == "11111111-2222-3333-4444-555555555555")
    }

    @Test("platform env-var and heading mapping; macOS has neither")
    func mappings() {
        // Given/When/Then: each simulator platform maps to its variables and heading, macOS to none.
        #expect(SimulatorList.deviceEnvironmentVariable(for: .iOS) == "SIM_DEVICE_IOS")
        #expect(SimulatorList.deviceEnvironmentVariable(for: .visionOS) == "SIM_DEVICE_VISIONOS")
        #expect(SimulatorList.deviceEnvironmentVariable(for: .macOS) == nil)
        #expect(SimulatorList.deviceTypeEnvironmentVariable(for: .iOS) == "SIM_DEVICE_TYPE_IOS")
        #expect(SimulatorList.deviceTypeEnvironmentVariable(for: .visionOS) == "SIM_DEVICE_TYPE_VISIONOS")
        #expect(SimulatorList.deviceTypeEnvironmentVariable(for: .macOS) == nil)
        #expect(SimulatorList.listHeading(for: .visionOS) == "visionOS")
        #expect(SimulatorList.listHeading(for: .macOS) == nil)
    }

    /// The per-worktree device NAME is just another name to the parse — it carries
    /// parentheses, which must not confuse the UDID scan.
    @Test("a worktree-suffixed device name resolves like any other")
    func worktreeSuffixedName() {
        // Given: an unsuffixed device and two worktree-suffixed ones of the same model.
        let output = """
        == Devices ==
        -- iOS 26.5 --
            iPhone 17 Pro (11111111-2222-3333-4444-555555555555) (Shutdown)
            iPhone 17 Pro (exampleapp-1-first) (22222222-3333-4444-5555-666666666666) (Shutdown)
            iPhone 17 Pro (exampleapp-2-second) (33333333-4444-5555-6666-777777777777) (Booted)
        """
        // When/Then: a suffixed name resolves to its own device.
        #expect(SimulatorList.udid(ofDevice: "iPhone 17 Pro (exampleapp-2-second)",
                                   heading: "iOS",
                                   osVersion: "26.5",
                                   inListOutput: output) == "33333333-4444-5555-6666-777777777777")
        // The unsuffixed name must NOT pick up a suffixed sibling (the escape hatch stays literal).
        #expect(SimulatorList.udid(ofDevice: "iPhone 17 Pro",
                                   heading: "iOS",
                                   osVersion: "26.5",
                                   inListOutput: output) == "11111111-2222-3333-4444-555555555555")
    }

    /// A prefix match such as `contains("<name> (")` would return whichever clone is listed first.
    @Test("udid(ofDevice:) is anchored to the exact name, not a clone listed before it")
    func clonesDoNotMatch() {
        // Given: Xcode's parallel-test clone and CoreSimulator's `(clone)` precede the real device.
        let output = """
        == Devices ==
        -- iOS 26.5 --
            Clone 1 of iPhone 17 Pro (wt) (11111111-1111-1111-1111-111111111111) (Booted)
            iPhone 17 Pro (wt) (clone) (22222222-2222-2222-2222-222222222222) (Shutdown)
            iPhone 17 Pro (wt) (33333333-3333-3333-3333-333333333333) (Shutdown)
        """

        // When: the device is resolved by name.
        let udid = SimulatorList.udid(ofDevice: "iPhone 17 Pro (wt)",
                                      heading: "iOS",
                                      osVersion: "26.5",
                                      inListOutput: output)

        // Then: the exact-named device wins; with only clones listed, nothing does.
        #expect(udid == "33333333-3333-3333-3333-333333333333")
        let clonesOnly = output.split(separator: "\n").dropLast().joined(separator: "\n")
        let cloneMatch = SimulatorList.udid(ofDevice: "iPhone 17 Pro (wt)",
                                            heading: "iOS",
                                            osVersion: "26.5",
                                            inListOutput: clonesOnly)
        #expect(cloneMatch == nil, "a clone is never the device")
    }
}
