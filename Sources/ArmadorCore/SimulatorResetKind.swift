//
//  SimulatorResetKind.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Which reset `armador sim-reset` gives the checkout's device before a UI-test run
/// (`specs/testing-strategy.md` § UI-test lane).
public enum SimulatorResetKind: String, Sendable, Equatable {
    /// The scheme's apps and extensions reset in place on the booted device (``SimulatorAppResetPlan``),
    /// with no shutdown.
    case light
    /// Shutdown plus factory erase, then a boot: what `armador sim-erase` does, followed by the boot.
    case full
}
