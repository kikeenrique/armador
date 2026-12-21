//
//  DocsCommand+Nested.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador docs --check` on the Swift packages nested in an app's repository: each read with
//  `swift package dump-package`, built once with `swift package dump-symbol-graph`, and each catalogued
//  module converted by `docc convert` from its own symbol graphs (`DocsNestedDocc`).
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

    /// Checks each module of `package`: the package is built once for the Mac and its symbol graphs
    /// dumped, then each module's catalog is converted with only its own graphs; the names of the modules
    /// that failed. A package that does not build fails every module, its build output shown once.
    func check(_ package: DocsNestedPackage, root: URL, environment: [String: String]) async throws -> [String] {
        let names = package.modules.map(\.name)
        let packageFolder = root.appendingPathComponent(package.folder)
        let dump = try await run("swift",
                                 DocsNestedDocc.dumpSymbolGraphArguments(packageFolder: packageFolder.path),
                                 environment: environment)
        let graphs = dump.status == 0 ? symbolGraphFolder(output: dump.log, packageFolder: packageFolder) : nil
        guard let graphs else {
            let status = dump.status == 0 ? 1 : dump.status
            let log = dump.status == 0 ? dump.log + "\n" + DocsNestedDocc.missingGraphsLine : dump.log
            let verdicts = DocsNestedDocc.buildFailedVerdicts(modules: names, log: log, status: status)
            for (name, verdict) in zip(names, verdicts) {
                _ = report(verdict, module: name)
            }
            return names
        }
        let graphFiles = try FileManager.default.contentsOfDirectory(atPath: graphs.path)

        var failed: [String] = []
        for module in package.modules {
            let (log, status) = try await convert(module,
                                                  package: package,
                                                  graphs: (graphs, graphFiles),
                                                  root: root,
                                                  environment: environment)
            if report(DocsCheckVerdict(doccLog: log, exitStatus: status), module: module.name) {
                failed.append(module.name)
            }
        }
        return failed
    }

    /// Copies `packageModule`'s own graph files out of the package's graph folder into a folder of the
    /// module's own, then converts its catalog with them: docc's combined output and exit status.
    private func convert(_ packageModule: DocsPackageModule,
                         package: DocsNestedPackage,
                         graphs: (folder: URL, files: [String]),
                         root: URL,
                         environment: [String: String]) async throws -> (log: String, status: Int32) {
        let manager = FileManager.default
        let module = packageModule.name
        let catalog = packageModule.catalog.map { root.appendingPathComponent($0).path }
        let own = DocsNestedDocc.graphDirectory(root: root, folder: package.folder, module: module)
        try manager.createDirectory(at: own, withIntermediateDirectories: true)
        for file in DocsNestedDocc.moduleGraphFiles(module: module, in: graphs.files) {
            try manager.copyItem(at: graphs.folder.appendingPathComponent(file), to: own.appendingPathComponent(file))
        }
        let arguments = DocsNestedDocc.doccConvertArguments(
            catalog: catalog,
            module: module,
            graphDirectory: own.path,
            outputPath: DocsNestedDocc.archivePath(root: root, folder: package.folder, module: module).path
        )
        return try await run("xcrun", arguments, environment: environment)
    }

    /// The folder `dump-symbol-graph` wrote the graphs into: the one its `output` names, else the first of
    /// the known places under the package's `.build` that exists; nil when there is none.
    private func symbolGraphFolder(output: String, packageFolder: URL) -> URL? {
        let manager = FileManager.default
        if let named = DocsNestedDocc.symbolGraphFolder(fromOutput: output, packageFolder: packageFolder.path),
           manager.fileExists(atPath: named) {
            return URL(fileURLWithPath: named)
        }
        let entries = (try? manager.contentsOfDirectory(atPath: packageFolder.appendingPathComponent(".build").path)) ?? []
        return DocsNestedDocc.fallbackSymbolGraphFolders(buildEntries: entries)
            .map { packageFolder.appendingPathComponent($0) }
            .first { manager.fileExists(atPath: $0.path) }
    }

    /// One run of `executable` with `arguments`: its combined output and exit status. A program that
    /// cannot be launched counts as its exit status (127 / 126), like any other failure.
    private func run(_ executable: String,
                     _ arguments: [String],
                     environment: [String: String]) async throws -> (log: String, status: Int32) {
        do {
            let log = try await Shell.run(executable, arguments, environment: environment, stream: false)
            return (log, 0)
        } catch let error as CommandError {
            return (error.output, error.exitCode)
        }
    }
}
