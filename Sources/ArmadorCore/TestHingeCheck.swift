//
//  TestHingeCheck.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore

/// Whether `armador test --hinge` may run, decided before anything is built.
///
/// A fold exists only on an iOS foldable, and the foldable is told apart the way the showcase tells it
/// apart: the run's model, `SIM_DEVICE_TYPE_IOS`, is the model mise.toml names in `SIM_DEVICE_TYPE_DUO`.
/// `simctl` describes no device type as foldable, so the `[env]` pair is the only source.
public enum TestHingeCheck {
    /// The mise `[env]` variable naming the foldable model.
    public static let foldableDeviceTypeVariable = "SIM_DEVICE_TYPE_DUO"

    /// Why `pose` cannot be set on this run, or nil when it can.
    ///
    /// - Parameters:
    ///   - pose: The typed `--hinge` pose.
    ///   - platform: The run's platform.
    ///   - environment: The process environment (mise.toml `[env]` plus any prefix).
    /// - Returns: The refusal message, or nil.
    public static func refusal(pose: ShowcaseHingePose,
                               platform: Platform,
                               environment: [String: String]) -> String? {
        guard platform == .iOS else {
            return "--hinge \(pose.rawValue) folds an iOS foldable simulator; \(platform.rawValue) has none"
        }
        guard let typeVariable = SimulatorList.deviceTypeEnvironmentVariable(for: platform) else {
            return "--hinge \(pose.rawValue) needs a simulator; \(platform.rawValue) has none"
        }
        guard let deviceType = environment[typeVariable], !deviceType.isEmpty,
              let foldable = environment[foldableDeviceTypeVariable], !foldable.isEmpty else {
            return """
            --hinge \(pose.rawValue) needs \(typeVariable) and \(foldableDeviceTypeVariable) from \
            mise.toml [env]; run it through `mise run test …`
            """
        }
        guard deviceType == foldable else {
            return """
            --hinge \(pose.rawValue) needs a foldable device, but \(typeVariable) is '\(deviceType)'; \
            run on this worktree's foldable with a \(typeVariable)='\(foldable)' prefix \
            (\(foldableDeviceTypeVariable))
            """
        }
        return nil
    }
}
