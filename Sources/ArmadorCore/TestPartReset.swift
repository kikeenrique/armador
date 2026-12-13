//
//  TestPartReset.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How a run of a test-parts group cleans its device first: the parts file's `erase` key
/// (`specs/build-and-commands.md` § Tests, *`test-parts`*).
///
/// armador avoids shutting a simulator down, because every system service inside it dies and a Mac in
/// developer crash-report mode raises one dialog per service. So `erase: true` resets the app in place on
/// the booted device (``SimulatorAppResetPlan``), and only the explicit `erase: "device"` still shuts the
/// device down and factory-erases it. `false`, the default, leaves the device as it is.
public enum TestPartReset: String, Sendable, Equatable, Decodable {
    /// No reset: the run takes the device as the previous run left it.
    case none
    /// `erase: true` — the scheme's apps uninstalled, their privacy grants and the keychain reset, on the
    /// booted device, with no shutdown.
    case app
    /// `erase: "device"` — shutdown plus `simctl erase`, a factory-clean device, for a run that truly needs
    /// one; it prints a warning when it runs.
    case device

    /// The value `erase` takes in the file for a factory erase.
    public static let deviceValue = "device"

    /// Decodes `true`, `false` or `"device"`; any other string is refused, naming the accepted values.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let flag = try? container.decode(Bool.self) {
            self = flag ? .app : .none
            return
        }
        let text = try container.decode(String.self)
        guard text == Self.deviceValue else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "erase is true, false or \"\(Self.deviceValue)\", not \"\(text)\""
            )
        }
        self = .device
    }
}
