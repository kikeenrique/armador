//
//  SupportWriteCommand.swift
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

/// Installs, updates and removes the shared way of working and the shared task shims in the app.
///
/// An app calls it from its `mise.toml` `postinstall` hook, so the files always match the pinned
/// armador; they are tracked, and a pin bump and the diff it causes belong in one commit.
struct SupportWriteCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "support-write",
        abstract: "Write, update and remove .armador/wow.md, the shared lint rules, the shared formatter settings "
            + "and the shared mise tasks, from this armador's support files."
    )

    func run() throws {
        let result = try SupportSync.write(SupportCommandContext.generatedFiles(), root: SupportCommandContext.root)
        if result.written.isEmpty, result.removed.isEmpty {
            ArmadorLog.output.info("✓ the generated files are current")
            return
        }
        if !result.written.isEmpty {
            ArmadorLog.output.info("✓ wrote \(result.written.count) generated file(s):")
            for path in result.written {
                ArmadorLog.output.info("  • \(path)")
            }
        }
        if !result.removed.isEmpty {
            ArmadorLog.output.info("✓ removed \(result.removed.count) file(s) this armador no longer ships:")
            for path in result.removed {
                ArmadorLog.output.info("  • \(path)")
            }
        }
    }
}
