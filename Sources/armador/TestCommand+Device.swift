//
//  TestCommand+Device.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `--device`: the environment the run resolves its simulator from, the label its files are named by,
//  and the banner lines naming both and the Duo display the UI tests set. Internal rather than private
//  only because they live in their own file.
//

import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// The label the run's files are named by: `--label` plus the device's suffix
    /// (``TestDevice/label(base:)``); `--label` as typed for the iPhone or no `--device`.
    var runLabel: String {
        device?.label(base: label) ?? label
    }

    /// `environment` pointed at the typed device (``TestDevice/applied(to:)``), with the
    /// `▶ run device:` line printed; `environment` itself when no `--device` was typed.
    ///
    /// - Parameter environment: The toolchain environment (mise.toml `[env]` plus the pinned Xcode).
    /// - Throws: `BuildDestinationError.missing` outside `mise run`.
    /// - Returns: The environment the run resolves its simulator from.
    func deviceEnvironment(over environment: [String: String]) throws -> [String: String] {
        guard let device else {
            return environment
        }
        let applied = try device.applied(to: environment)
        announce(device, environment: applied)
        return applied
    }

    /// Prints the `▶ run device:` line: the typed device, the model and name it resolved to, and the
    /// label its files are written under, so a log answers which device a run used.
    private func announce(_ device: TestDevice, environment: [String: String]) {
        let target = try? SimulatorList.target(for: platform, environment: environment)
        let model = target.map { "\($0.device), model \($0.deviceType)" } ?? "no simulator resolved"
        let variable = device.display.deviceTypeVariable ?? "none"
        let labelText = runLabel.isEmpty ? "none" : runLabel
        ArmadorLog.diagnostics.info("▶ run device: \(device.rawValue) — \(model) (\(variable)); label \(labelText)")
        if let display = device.duoDisplay {
            ArmadorLog.diagnostics.info("▶ duo display: \(display) — the UI tests set it with XCUIDevice.hinge")
        }
    }
}
