//
//  MicrophoneGrantDecision.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `armador sim-grant-microphone` does about the state it read.
public enum MicrophoneGrantDecision: Equatable, Sendable {
    /// The access is already allowed: write nothing.
    case alreadyAllowed
    /// The access is not allowed: write the grant row (when the run was asked to apply).
    case grant
}
