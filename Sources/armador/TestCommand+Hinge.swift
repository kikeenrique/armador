//
//  TestCommand+Hinge.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The iPhone Duo's fold, set on the run's own device before xcodebuild starts when `--device` names
//  one of its displays. Internal rather than private only because it lives in its own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// Sets the fold a `--device duo-cover|duo-inner` run needs (``TestDevice/hingePose``); does
    /// nothing for any other device, without `--device`, or on a run that runs no test.
    ///
    /// - Parameters:
    ///   - runsTests: Whether the build mode runs tests.
    ///   - requestsClones: Whether xcodebuild is asked for parallel clones.
    ///   - udid: The worktree device's UDID.
    func foldIfDuo(runsTests: Bool, requestsClones: Bool, udid: String?) async throws {
        guard runsTests, let pose = device?.hingePose else {
            return
        }
        try await foldDevice(pose, requestsClones: requestsClones, udid: udid)
    }

    /// Folds or unfolds the worktree device and prints the confirmed pose on the `▶ hinge:` line.
    ///
    /// The pose lives on the device it is set on, so a run on clones would test on devices that never
    /// got it: such a run is refused rather than silently run on the wrong display. The device is
    /// already booted — a run without clones pre-boots it (`TestDeviceBootPolicy`).
    ///
    /// - Parameters:
    ///   - pose: The pose the `--device` display needs (``TestDevice/hingePose``).
    ///   - requestsClones: Whether xcodebuild is asked for parallel clones.
    ///   - udid: The worktree device's UDID.
    func foldDevice(_ pose: ShowcaseHingePose, requestsClones: Bool, udid: String?) async throws {
        let option = device.map { "--device \($0.rawValue)" } ?? "the fold"
        guard !requestsClones else {
            throw ValidationError("""
            \(option) folds this worktree's device, and a run on clones would not carry the pose; add \
            --no-parallel or forward a -testPlan
            """)
        }
        guard let udid else {
            throw ValidationError("\(option) needs a simulator UDID, and none was resolved")
        }
        let line = try await SimulatorFold.set(pose, udid: udid)
        // The posture line before it says whether an `axe hinge` was sent; a settled device gets none.
        ArmadorLog.diagnostics.info("▶ hinge: \(line) (confirmed with axe posture)")
    }
}
