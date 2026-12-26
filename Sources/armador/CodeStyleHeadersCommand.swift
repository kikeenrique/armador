//
//  CodeStyleHeadersCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador code-style-headers` — the I/O around ArmadorCore's `CodeStyleHeaders`, which checks or
/// applies the module-aware Swift file headers (specs/build-and-commands.md § Style, docs,
/// housekeeping).
struct CodeStyleHeadersCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "code-style-headers",
        abstract: "Check (--check) or apply (--fix) the module-aware Swift file headers."
    )

    @Argument(parsing: .allUnrecognized, help: "--check | --fix, then paths relative to the repo root.")
    var arguments: [String] = []

    /// Writes `lines` raw on stderr, each ended by a newline.
    private static func writeStandardError(_ lines: [String]) {
        ArmadorLogStream.write(.standardError, lines.map { $0 + "\n" }.joined())
    }

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ code-style-headers: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let manifests = try FactsAccess.manifestPaths(root: root)
        let package = try FactsAccess.facts().package
        let surface = try ReleaseConfig.codeStyleSurface(root: root, manifests: manifests, package: package)
        let mismatches: [String]
        do {
            let (mode, paths) = try CodeStyleHeaders.parse(arguments, defaults: surface.defaults)
            let formatter = try ReleaseConfig.headerFormatter(root: root,
                                                              manifests: manifests,
                                                              package: package,
                                                              nestedPackages: surface.nestedPackages)
            mismatches = try CodeStyleHeaders.run(mode: mode, paths: paths, root: root, formatter: formatter)
        } catch let error as CodeStyleHeaderError {
            Self.writeStandardError([error.message])
            throw ExitCode(1)
        } catch {
            Self.writeStandardError([error.localizedDescription])
            throw ExitCode(1)
        }
        guard mismatches.isEmpty else {
            Self.writeStandardError(CodeStyleHeaders.failureLines(mismatches: mismatches))
            throw ExitCode(1)
        }
    }
}
