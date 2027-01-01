//
//  SimulatorLogPlan+Device.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension SimulatorLogPlan {
    /// The checkout's own simulator for the platform, as `mise.toml` `[env]` names it.
    struct CheckoutDevice: Sendable, Equatable {
        public let name: String
        /// Nil when no such device exists yet.
        public let udid: String?

        public init(name: String, udid: String?) {
            self.name = name
            self.udid = udid
        }
    }

    /// Why no simulator can be read.
    enum DeviceError: Error, Equatable, CustomStringConvertible {
        /// The checkout's simulator does not exist yet.
        case checkoutDeviceMissing(name: String)
        /// The checkout's simulator exists and is not booted.
        case checkoutDeviceNotBooted(name: String)
        /// The environment names no checkout simulator, and none is booted.
        case nothingBooted
        /// The environment names no checkout simulator, and several are booted.
        case severalBooted([BootedDevice])

        public var description: String {
            switch self {
            case let .checkoutDeviceMissing(name):
                "no simulator \(name) exists yet, so nothing has run on it (pass --udid to read another)"
            case let .checkoutDeviceNotBooted(name):
                """
                the simulator \(name) is not booted — the app must still be running there: a simulator's debug \
                and info lines cannot be recovered afterwards (pass --udid to read another)
                """
            case .nothingBooted:
                "no booted simulator — start one (or pass --udid)"
            case let .severalBooted(devices):
                "\(devices.count) booted simulators — pass --udid:\n  "
                    + devices.map { "\($0.name) (\($0.runtime)) \($0.udid)" }.joined(separator: "\n  ")
            }
        }
    }

    /// The simulator to read: `udid` verbatim when given, else the checkout's own, which has to be booted.
    /// With no `checkout` (the environment names none), the single booted simulator.
    static func device(udid: String?,
                       checkout: CheckoutDevice?,
                       booted: [BootedDevice]) throws(DeviceError) -> BootedDevice {
        if let udid {
            return booted.first { $0.udid == udid } ?? BootedDevice(name: "device", udid: udid, runtime: "unlisted")
        }
        if let checkout {
            guard let checkoutUDID = checkout.udid else {
                throw .checkoutDeviceMissing(name: checkout.name)
            }
            guard let device = booted.first(where: { $0.udid == checkoutUDID }) else {
                throw .checkoutDeviceNotBooted(name: checkout.name)
            }
            return device
        }
        guard let device = booted.first else {
            throw .nothingBooted
        }
        guard booted.count == 1 else {
            throw .severalBooted(booted)
        }
        return device
    }
}
