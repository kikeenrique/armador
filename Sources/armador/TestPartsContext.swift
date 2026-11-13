//
//  TestPartsContext.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
    /// Erases and boots a run's device when a run after the first asks for it.
    let devices: TestPartsDevices
}
