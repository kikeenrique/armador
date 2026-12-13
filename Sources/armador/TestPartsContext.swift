//
//  TestPartsContext.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What every part of one `armador test-parts` group shares: how a run's child is started, and the
/// devices it lands on.
struct TestPartsContext: Sendable {
    /// The scheme every run takes.
    let scheme: String
    /// The options every run's `armador test` gets after its own.
    let forwarded: [String]
    /// This armador binary (``TestPartsCommand/ownProgram``).
    let program: String
    /// `armador test`'s subcommand name.
    let subcommand: String
    /// Prepares a run's device again when a run after the first asks for an erase.
    let devices: TestPartsDevices
}
