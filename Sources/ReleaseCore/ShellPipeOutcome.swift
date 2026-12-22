//
//  ShellPipeOutcome.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  How the two children of one `Shell.pipe` ended, with or without a line filter between them; `Shell.pipe`
//  turns it into its `CommandError` contract.
//

import Foundation

/// Both exit codes of a pipe, the consumer's captured output and whether it read all it was given.
struct ShellPipeOutcome {
    /// The producer's exit code (127/126 when it could not be launched).
    let producerCode: Int32
    /// The consumer's exit code (127/126 when it could not be launched).
    let consumerCode: Int32
    /// The consumer's combined output.
    let captured: Data
    /// Whether the consumer stopped reading before the producer's output ended.
    let wasCutShort: Bool
}
