//
//  SharedSettingsReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How an app's own lint or format file differs from the shared one: the differences the app may have,
/// which are printed so that its owner sees how far it is from the shared set, and the refused ones,
/// which fail the check. One line each.
public struct SharedSettingsReport: Equatable, Sendable {
    /// The allowed differences, in the order found.
    public var allowed: [String]
    /// The refused differences, in the order found.
    public var refused: [String]

    public init(allowed: [String] = [], refused: [String] = []) {
        self.allowed = allowed
        self.refused = refused
    }

    /// Adds the lines of `other` after these.
    public mutating func append(_ other: SharedSettingsReport) {
        allowed += other.allowed
        refused += other.refused
    }
}
