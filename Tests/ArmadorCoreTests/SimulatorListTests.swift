//
//  SimulatorListTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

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
        let udid = SimulatorList.udid(ofDevice: "Apple Vision Pro",
                                      heading: "visionOS",
                                      osVersion: "26.5",
                                      inListOutput: listOutput)
        #expect(udid == "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
    }

    @Test("a device absent from the pinned runtime returns nil")
    func absentDevice() {
        let udid = SimulatorList.udid(ofDevice: "Apple Vision Pro",
                                      heading: "visionOS",
                                      osVersion: "25.0",
                                      inListOutput: listOutput)
        #expect(udid == nil)
    }

    @Test("device-name matching does not cross sections")
    func sectionScoping() {
        let udid = SimulatorList.udid(ofDevice: "iPhone 17 Pro",
                                      heading: "iOS",
                                      osVersion: "26.5",
                                      inListOutput: listOutput)
        #expect(udid == "11111111-2222-3333-4444-555555555555")
    }

    @Test("platform env-var and heading mapping; macOS has neither")
    func mappings() {
        #expect(SimulatorList.deviceEnvironmentVariable(for: .iOS) == "SIM_DEVICE_IOS")
        #expect(SimulatorList.deviceEnvironmentVariable(for: .visionOS) == "SIM_DEVICE_VISIONOS")
        #expect(SimulatorList.deviceEnvironmentVariable(for: .macOS) == nil)
        #expect(SimulatorList.listHeading(for: .visionOS) == "visionOS")
        #expect(SimulatorList.listHeading(for: .macOS) == nil)
    }
}
