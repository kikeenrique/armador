//
//  SimulatorLogPlanDeviceTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("SimulatorLogPlan — the simulator to read")
struct SimulatorLogPlanDeviceTests {
    private static let phone = SimulatorLogPlan.BootedDevice(name: "iPhone 18 Pro (app)",
                                                             udid: "11111111-0000-4000-8000-000000000000",
                                                             runtime: "iOS 27.2")
    private static let television = SimulatorLogPlan.BootedDevice(name: "Apple TV 4K (app)",
                                                                  udid: "22222222-0000-4000-8000-000000000000",
                                                                  runtime: "tvOS 27.2")
    private static let checkout = SimulatorLogPlan.CheckoutDevice(name: television.name, udid: television.udid)

    @Test("the checkout's simulator is read while others are booted")
    func checkoutDeviceAmongSeveral() throws {
        // Given: two booted simulators, the second of them the checkout's.
        let booted = [Self.phone, Self.television]

        // When: no --udid is typed.
        let device = try SimulatorLogPlan.device(udid: nil, checkout: Self.checkout, booted: booted)

        // Then: the checkout's, with no question about the other.
        #expect(device == Self.television)
    }

    @Test("a typed --udid wins over the checkout's simulator, listed as booted or not")
    func typedUDIDWins() throws {
        // Given: both simulators booted, and a UDID that is in no listing.
        let booted = [Self.phone, Self.television]
        let unlisted = "33333333-0000-4000-8000-000000000000"

        // When: each of the phone's UDID and the unlisted one is typed.
        let listedDevice = try SimulatorLogPlan.device(udid: Self.phone.udid, checkout: Self.checkout, booted: booted)
        let unlistedDevice = try SimulatorLogPlan.device(udid: unlisted, checkout: Self.checkout, booted: booted)

        // Then: each is read as typed.
        #expect(listedDevice == Self.phone)
        #expect(unlistedDevice.udid == unlisted)
    }

    @Test("a checkout's simulator that is not booted is refused by name, even with another one booted")
    func checkoutDeviceNotBooted() {
        // Given: only the phone is booted, and the checkout's simulator is the Apple TV.
        // When/Then: the phone is not read in its place.
        let refusal = SimulatorLogPlan.DeviceError.checkoutDeviceNotBooted(name: Self.television.name)
        #expect(throws: refusal) {
            try SimulatorLogPlan.device(udid: nil, checkout: Self.checkout, booted: [Self.phone])
        }

        // Then: the line names the simulator and says that the app must be running.
        #expect(refusal.description.contains(Self.television.name))
        #expect(refusal.description.contains("the app must still be running"))
    }

    @Test("a checkout's simulator that does not exist yet is refused by name")
    func checkoutDeviceMissing() {
        // Given: the environment names a simulator that was never created.
        let checkout = SimulatorLogPlan.CheckoutDevice(name: Self.television.name, udid: nil)

        // When/Then: the booted phone is not read in its place.
        #expect(throws: SimulatorLogPlan.DeviceError.checkoutDeviceMissing(name: Self.television.name)) {
            try SimulatorLogPlan.device(udid: nil, checkout: checkout, booted: [Self.phone])
        }
    }

    @Test("with no checkout simulator named, the single booted one is read, and none or several are refused")
    func noCheckoutDevice() throws {
        // Given: an environment that names no simulator.
        // When/Then: the only booted one is read.
        #expect(try SimulatorLogPlan.device(udid: nil, checkout: nil, booted: [Self.phone]) == Self.phone)

        // When/Then: with none booted there is nothing to read.
        #expect(throws: SimulatorLogPlan.DeviceError.nothingBooted) {
            try SimulatorLogPlan.device(udid: nil, checkout: nil, booted: [])
        }

        // When/Then: several are an error that lists them.
        #expect(throws: SimulatorLogPlan.DeviceError.severalBooted([Self.phone, Self.television])) {
            try SimulatorLogPlan.device(udid: nil, checkout: nil, booted: [Self.phone, Self.television])
        }
    }
}
