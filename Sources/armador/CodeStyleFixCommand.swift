//
//  CodeStyleFixCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador code-style-fix` — the module-aware headers in process, then SwiftFormat; the paths and the
//  argv are ArmadorCore's `CodeStyleFixInvocation` (specs/build-and-commands.md § Style, docs,
//  housekeeping).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct CodeStyleFixCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "code-style-fix",
        abstract: """
        Apply module-aware Swift headers + SwiftFormat (default: the modules folder, the Tuist/ folder, \
        each project's Project.swift, Tuist.swift, scripts, tools, each package nested at the first level, any \
        other source folder of a target, those that exist; a Swift package: every target's folder, Package.swift).
        """
    )

    @Argument(help: "Paths to fix, relative to the repo root.")
    var paths: [String] = []

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ code-style-fix: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        // Before the headers, so that a refused run leaves every file as it was. SwiftFormat alone: the
        // fixer runs no SwiftLint.
        let toolFailures = await StyleToolProbe.failures(of: [.swiftFormat])
        guard toolFailures.isEmpty else {
            try CheckFailure.stop(toolFailures.map(\.line))
        }
        let manifests = try FactsAccess.manifestPaths(root: root)
        let package = try FactsAccess.facts().package
        let surface = try ReleaseConfig.codeStyleSurface(root: root, manifests: manifests, package: package)
        let paths = CodeStyleFixInvocation.paths(paths, defaults: surface.defaults)
        do {
            let formatter = try ReleaseConfig.headerFormatter(root: root,
                                                              manifests: manifests,
                                                              package: package,
                                                              nestedPackages: surface.nestedPackages)
            _ = try CodeStyleHeaders.run(mode: .fix, paths: paths, root: root, formatter: formatter)
        } catch let error as CodeStyleHeaderError {
            ArmadorLogStream.write(.standardError, "\(error.message)\n")
            throw ExitCode(1)
        } catch {
            ArmadorLogStream.write(.standardError, "\(error.localizedDescription)\n")
            throw ExitCode(1)
        }
        do {
            try await Shell.run("swiftformat", ReleaseConfig.swiftFormatArguments(paths: paths,
                                                                                  root: root,
                                                                                  manifests: manifests,
                                                                                  package: package))
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ `\(error.executable)` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
    }
}
