//
//  TestDeviceTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

/// `--device` on `armador test`, `sim-erase` and `sim-prep`: the values it parses, the model variable,
/// Duo display and label suffix each maps to, the label a run writes under, the refusal off iOS, and the
/// environment that points the run's simulator at the device.
@Suite("armador test --device — parsing, the device mapping, labels, refusals, the environment")
struct TestDeviceTests {
    /// The mapping one device must have.
    struct Mapping {
        let variable: String
        let duoDisplay: String?
        let suffix: String?
    }

    private let environment = [
        "SIM_DEVICE_TYPE_IOS": "iPhone 18 Pro",
        "SIM_DEVICE_IOS": "iPhone 18 Pro (exampleapp-1-first)",
        "SIM_DEVICE_TYPE_DUO": "iPhone Duo",
        "SIM_DEVICE_TYPE_IPAD": "iPad Pro 13-inch (M5)",
        "WORKTREE_TAG": "exampleapp-1-first",
        "SIM_OS_VERSION": "27.2"
    ]

    /// What each device must map to, written as a `switch` with no `default:` so a new device is a
    /// compile error here until its mapping is stated.
    private func expectedMapping(_ device: TestDevice) -> Mapping {
        switch device {
        case .iPhone:
            Mapping(variable: "SIM_DEVICE_TYPE_IOS", duoDisplay: nil, suffix: nil)
        case .iPad:
            Mapping(variable: "SIM_DEVICE_TYPE_IPAD", duoDisplay: nil, suffix: "iPad")
        case .duoCover:
            Mapping(variable: "SIM_DEVICE_TYPE_DUO", duoDisplay: "cover", suffix: "DuoCover")
        case .duoInner:
            Mapping(variable: "SIM_DEVICE_TYPE_DUO", duoDisplay: "inner", suffix: "DuoInner")
        }
    }

    @Test("--device parses the four devices by their lane spelling, and nothing else")
    func parsesTheFourDevices() {
        // Given/When: the option's spellings, parsed through the raw value ArgumentParser reads.
        let parsed = ["iphone", "ipad", "duo-cover", "duo-inner"].map(TestDevice.init(rawValue:))

        // Then: each parses, in declaration order, and the showcase's canvas or display names do not.
        #expect(parsed == [.iPhone, .iPad, .duoCover, .duoInner])
        #expect(TestDevice.allCases.map(\.rawValue) == ["iphone", "ipad", "duo-cover", "duo-inner"])
        #expect(TestDevice(rawValue: "duo") == nil, "the Duo is chosen by display")
        #expect(TestDevice(rawValue: "ipad-portrait") == nil, "a canvas is not a device")
        #expect(TestDevice(rawValue: "macos") == nil, "the Mac is a platform, not a device")
    }

    @Test("each device reads its model from its own [env] variable, names its Duo display, and names its label",
          arguments: TestDevice.allCases)
    func mapping(device: TestDevice) {
        // Given: the mapping the device must have.
        let expected = expectedMapping(device)

        // When/Then: the device's display carries the variable and Duo display, and its label suffix
        // matches.
        #expect(device.display.deviceTypeVariable == expected.variable)
        #expect(device.duoDisplay == expected.duoDisplay)
        #expect(device.labelSuffix == expected.suffix)
        #expect(device.display.platform == .iOS, "every device is an iOS simulator")
    }

    @Test("the iPhone keeps the lane's label; the others append their suffix, alone on an empty label")
    func labels() {
        // Given/When/Then: the lane labels the tasks pass, and armador's empty default.
        #expect(TestDevice.iPhone.label(base: "UITests-iOS") == "UITests-iOS", "the default stays byte-identical")
        #expect(TestDevice.iPhone.label(base: "").isEmpty)
        #expect(TestDevice.iPad.label(base: "UITests-iOS") == "UITests-iOS-iPad")
        #expect(TestDevice.duoCover.label(base: "UITests-iOS") == "UITests-iOS-DuoCover")
        #expect(TestDevice.duoInner.label(base: "Unit") == "Unit-DuoInner")
        #expect(TestDevice.iPad.label(base: "") == "iPad")
    }

    @Test("every device is allowed on iOS", arguments: TestDevice.allCases)
    func allowedOnIOS(device: TestDevice) {
        // Given/When: the check for an iOS run.
        let refusal = device.refusal(platform: .iOS)

        // Then: nothing refuses it.
        #expect(refusal == nil, "unexpected refusal: \(refusal ?? "")")
    }

    @Test("every device is refused on macOS and visionOS, the iPhone included",
          arguments: TestDevice.allCases, [Platform.macOS, .visionOS])
    func refusedOffIOS(device: TestDevice, platform: Platform) throws {
        // Given/When: the check for a run on another platform.
        let refusal = try #require(device.refusal(platform: platform))

        // Then: the refusal names the device and the platform.
        #expect(refusal.contains("--device \(device.rawValue)") && refusal.contains(platform.rawValue), "got: \(refusal)")
    }

    @Test("the iPhone leaves the environment as it is: the canonical device, nothing swapped")
    func iPhoneLeavesTheEnvironment() throws {
        // Given/When: the iPhone applied to the mise environment.
        let applied = try TestDevice.iPhone.applied(to: environment)

        // Then: nothing changed.
        #expect(applied == environment)
    }

    @Test("the iPad and the Duo swap in this worktree's own device of their model",
          arguments: [TestDevice.iPad, .duoCover, .duoInner])
    func otherDevicesSwapTheDevice(device: TestDevice) throws {
        // Given: the model the device's variable names.
        let model = try #require(environment[expectedMapping(device).variable])

        // When: the device is applied to the mise environment.
        let applied = try device.applied(to: environment)

        // Then: the iOS pair names that model and `<model> (<tag>)`; the simulator target reads it, and
        // nothing else moved.
        #expect(applied["SIM_DEVICE_TYPE_IOS"] == model)
        #expect(applied["SIM_DEVICE_IOS"] == "\(model) (exampleapp-1-first)")
        let target = try SimulatorList.target(for: .iOS, environment: applied)
        #expect(target.deviceType == model && target.device == "\(model) (exampleapp-1-first)")
        #expect(applied["SIM_OS_VERSION"] == "27.2")
    }

    @Test("outside mise run, a missing model variable fails with its name", arguments: [TestDevice.iPad, .duoInner])
    func missingVariableFails(device: TestDevice) {
        // Given: an environment without the device's model variable.
        let variable = expectedMapping(device).variable
        var bare = environment
        bare[variable] = nil

        // When/Then: applying it throws the diagnostic every destination read gives.
        #expect(throws: BuildDestinationError.missing(variable: variable)) {
            try device.applied(to: bare)
        }
    }
}
