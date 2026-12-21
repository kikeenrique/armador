//
//  DocsCommand+Nested.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador docs --check` on the Swift packages nested in an app's repository: each read with
//  `swift package dump-package`, and each module doc-built through its package, in the package's folder
//  (`DocsNestedPackage`).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension DocsCommand {
    /// The Swift packages nested at the first level of the app's repository at `root`, each with its
    /// documented modules; a package that cannot be read stops the check, exit 1.
    func nestedPackages(root: URL, environment: [String: String]) async throws -> [DocsNestedPackage] {
        let tuistFolder = try FactsAccess.manifestPaths(root: root).tuistFolderPath
        var packages: [DocsNestedPackage] = []
        for folder in NestedPackages.folders(root: root, tuistFolder: tuistFolder) {
            let package: GatheredPackage
            do {
                let json = try await Shell.run("swift",
                                               GenerateInvocation.dumpPackageArguments(
                                                   root: root.appendingPathComponent(folder).path
                                               ),
                                               environment: environment,
                                               stream: false,
                                               mergeStandardError: false)
                package = try GatheredPackage(JSONDecoder().decode(SwiftPackageDump.self, from: Data(json.utf8)))
            } catch {
                try CheckFailure.stop([DocsNestedPackage.unreadableLine(folder: folder)])
            }
            let catalogs = DocsNestedPackage.catalogPaths(folder: folder, package: package, root: root)
            packages.append(DocsNestedPackage(folder: folder, package: package, catalogPaths: catalogs))
        }
        return packages
    }

    /// Checks each module of `package`, doc-built with the package's folder as the working directory,
    /// since xcodebuild opens the `Package.swift` of the directory it runs in; the names of the modules
    /// that failed.
    func check(_ package: DocsNestedPackage, root: URL, environment: [String: String]) async throws -> [String] {
        var failed: [String] = []
        for module in package.modules {
            let arguments = package.xcodebuildArguments(module: module, root: root)
            let (log, status) = try await inDirectory(root.appendingPathComponent(package.folder)) {
                try await docbuild(arguments: arguments, environment: environment)
            }
            if report(DocsCheckVerdict(folder: module.folder, log: log, exitStatus: status), module: module.name) {
                failed.append(module.name)
            }
        }
        return failed
    }

    /// Runs `body` with `directory` as the process's working directory, restoring the previous one after,
    /// also when `body` throws.
    func inDirectory<Result>(_ directory: URL, _ body: () async throws -> Result) async throws -> Result {
        let manager = FileManager.default
        let previous = manager.currentDirectoryPath
        guard manager.changeCurrentDirectoryPath(directory.path) else {
            try CheckFailure.stop(["✗ docs --check: cannot enter \(directory.path)"])
        }
        defer {
            _ = manager.changeCurrentDirectoryPath(previous)
        }
        return try await body()
    }
}
