//
//  SupportCheckCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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
        abstract: "Fail when .armador/wow.md, the shared lint rules, the shared formatter settings or a shared "
            + "mise task differ from this armador's support files."
    )

    /// Writes one line per drifted file on stderr and exits 1 (``CheckFailure``), or returns the files
    /// checked.
    @discardableResult
    static func requireCurrent() throws -> [GeneratedFile] {
        let files = try SupportCommandContext.generatedFiles()
        do {
            try SupportSync.requireCurrent(files, root: SupportCommandContext.root)
        } catch {
            try CheckFailure.stop(error.lines)
        }
        return files
    }

    func run() throws {
        try Self.requireCurrent()
        ArmadorLog.output.info("✓ the generated files are current")
    }
}
