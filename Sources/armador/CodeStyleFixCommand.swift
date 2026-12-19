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
        each project's Project.swift, Tuist.swift, scripts, each package nested at the first level, those that \
        exist; a Swift package: every target's folder, Package.swift).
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
        let manifests = try FactsAccess.manifestPaths(root: root)
        let package = try FactsAccess.facts().package
        let surface = ReleaseConfig.codeStyleSurface(root: root, manifests: manifests, package: package)
        let paths = CodeStyleFixInvocation.paths(paths, defaults: surface.defaults)
        do {
            let formatter = try ReleaseConfig.headerFormatter(root: root,
                                                              manifests: manifests,
                                                              package: package,
                                                              nestedPackages: surface.nestedPackages)
            _ = try CodeStyleHeaders.run(mode: .fix, paths: paths, root: root, formatter: formatter)
        } catch let error as CodeStyleHeaderError {
            FileHandle.standardError.write(Data("\(error.message)\n".utf8))
            throw ExitCode(1)
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            throw ExitCode(1)
        }
        do {
            let appConfiguration = root.appendingPathComponent(CodeStyleFixInvocation.appSwiftFormatConfiguration)
            let appConfigurationExists = FileManager.default.fileExists(atPath: appConfiguration.path)
            let arguments = package == nil
                ? CodeStyleFixInvocation.swiftFormatArguments(paths: paths,
                                                              tuistFolder: manifests.tuistFolderPath,
                                                              appConfigurationExists: appConfigurationExists)
                : CodeStyleFixInvocation.packageSwiftFormatArguments(paths: paths,
                                                                     appConfigurationExists: appConfigurationExists)
            try await Shell.run("swiftformat", arguments)
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ `\(error.executable)` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
    }
}
