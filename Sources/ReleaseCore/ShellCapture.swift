//
//  ShellCapture.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Subprocess

/// What one child run by `Shell.run` left behind: how it ended, every byte it printed to the
/// captured stream, and whether the bound stopped it.
struct ShellCapture: Sendable {
    /// How the child ended.
    let status: TerminationStatus
    /// The captured output, complete.
    let output: Data
    /// Whether the child was stopped at the `timeout` bound.
    let timedOut: Bool
}
