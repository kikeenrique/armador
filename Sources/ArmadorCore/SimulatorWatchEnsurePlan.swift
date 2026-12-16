//
//  SimulatorWatchEnsurePlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The order in which ensuring a watch simulator and its companion phone runs, decided from the
/// listings before anything is created.
///
/// Every refusal the listings already show comes first, so a refused pair leaves no device behind: a
/// watch that exists and is paired with a phone other than the one this checkout uses
/// (``SimulatorPairDecision/foreignPair(_:)``). When this checkout's phone does not exist yet, any pair
/// the watch has is with another phone.
public enum SimulatorWatchEnsurePlan {
    /// One step of the ensure, in the order it runs.
    public enum Step: Equatable, Sendable {
        /// Stop before anything is created: the watch is paired with another phone.
        case refuse(SimulatorPair)
        /// Create the companion phone if it does not exist yet.
        case ensurePhone
        /// Create the watch if it does not exist yet.
        case ensureWatch
        /// Pair the two unless they already are (``SimulatorPairDecision``).
        case pair
    }

    /// The steps for the watch and the phone as `simctl list devices` lists them (nil for one not
    /// created yet), and `pairs` as `simctl list pairs` lists them.
    public static func steps(watchUDID: String?, phoneUDID: String?, pairs: [SimulatorPair]) -> [Step] {
        if let watchUDID, let pair = pairs.first(where: { $0.watch.udid == watchUDID }), pair.phone.udid != phoneUDID {
            return [.refuse(pair)]
        }
        // The phone first, so a missing iOS pin stops the run before a watch is created that could not
        // be paired.
        return [.ensurePhone, .ensureWatch, .pair]
    }
}
