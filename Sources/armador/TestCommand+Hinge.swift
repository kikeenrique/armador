//
//  TestCommand+Hinge.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `--hinge`: the foldable's pose, set on the run's own device before xcodebuild starts. Internal
//  rather than private only because it lives in its own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// Folds or unfolds the worktree device and prints the confirmed pose on the `▶ hinge:` line.
    ///
    /// The pose lives on the device it is set on, so a run on clones would test on devices that never
    /// got it: the option is refused there rather than silently ignored. The device is already booted —
    /// a run without clones pre-boots it (`TestDeviceBootPolicy`).
    ///
    /// - Parameters:
    ///   - pose: The typed `--hinge` pose.
    ///   - requestsClones: Whether xcodebuild is asked for parallel clones.
    ///   - udid: The worktree device's UDID.
    func foldDevice(_ pose: ShowcaseHingePose, requestsClones: Bool, udid: String?) async throws {
        guard !requestsClones else {
            throw ValidationError("""
            --hinge \(pose.rawValue) folds this worktree's device, and a run on clones would not carry \
            the pose; add --no-parallel or forward a serial -testPlan
            """)
        }
        guard let udid else {
            throw ValidationError("--hinge \(pose.rawValue) needs a simulator UDID, and none was resolved")
        }
        let line = try await SimulatorFold.set(pose, udid: udid)
        ArmadorLog.diagnostics.info("▶ hinge: \(line) (set with axe hinge, confirmed with axe posture)")
    }
}
