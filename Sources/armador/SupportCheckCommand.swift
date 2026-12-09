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

    /// Writes one line per drifted file on stderr and exits 1, or returns.
    ///
    /// Not a `ValidationError`: ArgumentParser would follow it with the usage text, as if the command
    /// line were at fault rather than the checked files.
    static func requireCurrent() throws {
        let files = try SupportCommandContext.generatedFiles()
        do {
            try SupportSync.requireCurrent(files, root: SupportCommandContext.root)
        } catch {
            FileHandle.standardError.write(Data(error.lines.map { $0 + "\n" }.joined().utf8))
            throw ExitCode(error.exitCode)
        }
    }

    func run() throws {
        try Self.requireCurrent()
        ArmadorLog.output.info("✓ the generated files are current")
    }
}
