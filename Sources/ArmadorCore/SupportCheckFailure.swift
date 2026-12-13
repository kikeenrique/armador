//
//  SupportCheckFailure.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A failed `support-check`: the app's generated files drifted. It is a fault of the checked tree, not of
/// the command line, so the command reports it as a check failure and never as a usage error.
public struct SupportCheckFailure: Error, Equatable, Sendable {
    /// Every drifted file, in the order ``SupportSync/drift(_:root:fileManager:)`` found them.
    public let drift: [SupportDrift]

    /// The lines printed on stderr: one per drifted file, then the remedy.
    public var lines: [String] {
        SupportSync.failureLines(drift)
    }

    /// The process exit code, the one every other check exits with.
    public var exitCode: Int32 {
        1
    }

    public init(drift: [SupportDrift]) {
        self.drift = drift
    }
}
