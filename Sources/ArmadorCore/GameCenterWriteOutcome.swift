//
//  GameCenterWriteOutcome.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How far a plan was carried out.
public struct GameCenterWriteOutcome: Sendable {
    /// The step a run stopped at.
    public struct Stop: Sendable {
        /// The step that failed. Some of its requests may have been carried out.
        public let step: GameCenterWriteStep
        public let error: any Error
    }

    /// The steps that were finished, in order.
    public let done: [GameCenterWriteStep]
    /// Where the run stopped; nil when every step was finished.
    public let stop: Stop?
}
