//
//  MicrophoneGrantDecision.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// What `armador sim-grant-microphone` does about the state it read.
public enum MicrophoneGrantDecision: Equatable, Sendable {
    /// The access is already allowed: write nothing.
    case alreadyAllowed
    /// The access is not allowed: write the grant row (when the run was asked to apply).
    case grant
}
