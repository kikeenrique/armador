//
//  SimulatorShutdownWarning.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The line `armador sim-erase` and `armador sim-restart-core` print before they act: both shut
/// simulators down, which kills every system service inside them, and a Mac whose crash reporter shows
/// dialogs for background processes raises one per stopped service (`reference/gotchas.md`).
public enum SimulatorShutdownWarning {
    /// The warning for the repair command named `command`.
    public static func line(command: String) -> String {
        "⚠︎ \(command) shuts simulators down; on a Mac whose crash reporter shows dialogs for background "
            + "processes, each stopped service can raise one (armador machine reports the setting)"
    }
}
