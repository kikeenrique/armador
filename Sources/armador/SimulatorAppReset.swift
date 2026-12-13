//
//  SimulatorAppReset.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// The one way armador resets apps in place on a booted simulator: `armador sim-reset`'s light reset and
/// `armador test-parts`' `erase: true` both run ``SimulatorAppResetPlan`` through it.
enum SimulatorAppReset {
    /// Runs the plan's steps on the booted device `udid`, under the pinned Xcode's `simctl`; a failed step
    /// that is not tolerated throws. It prints nothing, so each caller names the device its own way.
    static func reset(udid: String, bundleIdentifiers: [String], environment: [String: String]) async throws {
        let plan = SimulatorAppResetPlan(udid: udid, bundleIdentifiers: bundleIdentifiers)
        for step in plan.steps {
            do {
                try await Shell.run(step.executable, step.arguments, environment: environment, echo: false, stream: false)
            } catch {
                guard step.tolerateFailure else {
                    throw error
                }
            }
        }
    }
}
