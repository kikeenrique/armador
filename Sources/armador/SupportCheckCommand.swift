//
//  SupportCheckCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Fails when the app's generated files are not what this armador writes — edited by hand, or left
/// behind by a pin bump. `armador machine` runs the same check as the first step of every run.
struct SupportCheckCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "support-check",
        abstract: "Fail when .armador/wow.md or a shared mise task differs from this armador's support files."
    )

    /// Throws with one line per drifted file, or returns.
    static func requireCurrent() throws {
        let drift = try SupportSync.drift(SupportCommandContext.generatedFiles(), root: SupportCommandContext.root)
        guard drift.isEmpty else {
            throw ValidationError(SupportSync.failureLines(drift).joined(separator: "\n"))
        }
    }

    func run() throws {
        try Self.requireCurrent()
        ArmadorLog.output.info("✓ the generated files are current")
    }
}
