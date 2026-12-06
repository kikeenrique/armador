//
//  SupportWriteCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Writes the shared way of working and the shared task shims into the app.
///
/// An app calls it from its `mise.toml` `postinstall` hook, so the files always match the pinned
/// armador; they are tracked, and a pin bump and the diff it causes belong in one commit.
struct SupportWriteCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "support-write",
        abstract: "Write .armador/wow.md and the shared mise tasks from this armador's support files."
    )

    func run() throws {
        let written = try SupportSync.write(SupportCommandContext.generatedFiles(), root: SupportCommandContext.root)
        if written.isEmpty {
            ArmadorLog.output.info("✓ the generated files are current")
        } else {
            ArmadorLog.output.info("✓ wrote \(written.count) generated file(s):")
            for path in written {
                ArmadorLog.output.info("  • \(path)")
            }
        }
    }
}
