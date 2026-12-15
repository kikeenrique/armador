//
//  WatchCompanionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("WatchCompanion")
struct WatchCompanionTests {
    private let environment = [
        "SIM_DEVICE_IOS": "iPhone 17 Pro (exampleapp-4-fourth)",
        "SIM_DEVICE_TYPE_IOS": "iPhone 17 Pro",
        "SIM_OS_VERSION": "26.5",
        "SIM_DEVICE_WATCHOS": "Apple Watch Series 11 (46mm) (exampleapp-4-fourth)",
        "SIM_DEVICE_TYPE_WATCHOS": "Apple Watch Series 11 (46mm)",
        "SIM_OS_VERSION_WATCHOS": "12.5"
    ]

    @Test("without SIM_DEVICE_WATCHOS_PHONE the watch pairs with the checkout's iPhone")
    func checkoutIPhone() throws {
        // Given/When: no dedicated phone named.
        let (target, source) = try WatchCompanion.target(environment: environment)

        // Then: the companion is the checkout's iPhone, exactly as an iOS run reads it.
        #expect(source == .checkoutIPhone)
        #expect(target == SimulatorTarget(device: "iPhone 17 Pro (exampleapp-4-fourth)",
                                          deviceType: "iPhone 17 Pro",
                                          heading: "iOS",
                                          osVersion: "26.5"))
    }

    @Test("with SIM_DEVICE_WATCHOS_PHONE the watch pairs with a phone of its own, on the iOS model and pin")
    func dedicatedPhone() throws {
        // Given: a dedicated phone named.
        let dedicated = environment.merging(["SIM_DEVICE_WATCHOS_PHONE": "Watch Phone (exampleapp-4-fourth)"]) { _, new in new }

        // When: the companion is read.
        let (target, source) = try WatchCompanion.target(environment: dedicated)

        // Then: that name, with SIM_DEVICE_TYPE_IOS and SIM_OS_VERSION; the checkout's iPhone is untouched.
        #expect(source == .dedicated)
        #expect(target == SimulatorTarget(device: "Watch Phone (exampleapp-4-fourth)",
                                          deviceType: "iPhone 17 Pro",
                                          heading: "iOS",
                                          osVersion: "26.5"))
    }

    @Test("an empty SIM_DEVICE_WATCHOS_PHONE counts as unset")
    func emptyIsUnset() throws {
        // Given/When: the variable set to the empty string.
        let (_, source) = try WatchCompanion
            .target(environment: environment.merging(["SIM_DEVICE_WATCHOS_PHONE": ""]) { _, new in new })
        // Then: the checkout's iPhone.
        #expect(source == .checkoutIPhone)
    }

    @Test("the companion still needs the iOS pins")
    func needsIOSPins() {
        // Given/When/Then: a dedicated phone without SIM_DEVICE_TYPE_IOS stops, naming that variable.
        let missing = environment
            .merging(["SIM_DEVICE_WATCHOS_PHONE": "Watch Phone"]) { _, new in new }
            .filter { $0.key != "SIM_DEVICE_TYPE_IOS" }
        #expect(throws: BuildDestinationError.missing(variable: "SIM_DEVICE_TYPE_IOS")) {
            try WatchCompanion.target(environment: missing)
        }
    }
}
