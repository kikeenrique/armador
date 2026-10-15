//
//  DocsCommand+Build.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs [--articles-only]`: the two builds of the merged archive (``DocsBuildInvocation``).
//  Each gathers its per-module archives in a temporary directory, deleted when the build ends, and
//  merges what is there. docc's and xcodebuild's own output is captured, never streamed: the articles
//  build keeps each catalog's in its log file, the full build shows xcsift's summary only when it
//  fails.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension DocsCommand {
    /// A new, empty temporary directory for one build's archives.
    static func makeStagingDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("armador-docs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// One catalog's conversion, its output written to `<logDirectory>/<Module>.log`; the module's
    /// name when docc succeeded, `nil` when it did not.
    static func convert(catalog: String,
                        into staging: URL,
                        logDirectory: String,
                        environment: [String: String]) async -> String? {
        let module = DocsCatalogs.moduleName(catalogPath: catalog)
        let output = staging.appendingPathComponent("\(module).doccarchive").path
        let log = URL(fileURLWithPath: logDirectory).appendingPathComponent("\(module).log")
        var converted: String?
        var text: String
        do {
            text = try await Shell.run("xcrun",
                                       DocsBuildInvocation.convertArguments(catalog: catalog, module: module, output: output),
                                       environment: environment,
                                       echo: false,
                                       stream: false)
            converted = module
        } catch let error as CommandError {
            text = error.output
        } catch {
            text = "\(error)\n"
        }
        try? Data(text.utf8).write(to: log)
        return converted
    }

    /// How many logs in `directory` are not empty.
    static func nonEmptyLogCount(in directory: String) -> Int {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
        return names.filter { name in
            guard name.hasSuffix(".log"),
                  let attributes = try? FileManager.default.attributesOfItem(atPath: directory + "/" + name) else {
                return false
            }
            return (attributes[.size] as? NSNumber)?.intValue ?? 0 > 0
        }
        .count
    }

    /// Prints xcsift's TOON summary of a failed build's output, raw, on stdout.
    static func summarise(failedBuildLog log: String, in staging: URL) async throws {
        let file = staging.appendingPathComponent("docbuild.log")
        try Data(log.utf8).write(to: file)
        let summary: String
        do {
            summary = try await Shell.run(
                "xcsift",
                DocsBuildInvocation.xcsiftArguments(),
                echo: false,
                stream: false,
                input: file
            )
        } catch let error as CommandError {
            summary = error.output
        }
        print(summary, terminator: "")
    }

    /// The `.doccarchive` directories at most ``DocsBuildInvocation/productsSearchDepth`` levels under
    /// `directory`, as paths starting with it.
    static func productArchives(under directory: String, depth: Int = 1) -> [String] {
        guard depth <= DocsBuildInvocation.productsSearchDepth,
              let names = try? FileManager.default.contentsOfDirectory(atPath: directory) else {
            return []
        }
        var archives: [String] = []
        for name in names {
            let path = directory + "/" + name
            guard DocsCatalogs.isDirectory(URL(fileURLWithPath: path), fileManager: .default) else {
                continue
            }
            if name.hasSuffix(".doccarchive") {
                archives.append(path)
            }
            archives += productArchives(under: path, depth: depth + 1)
        }
        return archives
    }

    /// `docc convert` of every catalog at once, then the merge. A catalog that fails to convert
    /// prints no `Converted:` line; the merge takes whatever archives exist.
    func buildArticlesOnly(root: URL, environment: [String: String]) async throws {
        let staging = try Self.makeStagingDirectory()
        defer {
            try? FileManager.default.removeItem(at: staging)
        }
        let logDirectory = DocsBuildInvocation.logDirectory
        try Self.remove(logDirectory)
        try FileManager.default.createDirectory(atPath: logDirectory, withIntermediateDirectories: true)

        let catalogs = DocsCatalogs.catalogPaths(root: root)
        await withTaskGroup(of: String?.self) { group in
            for catalog in catalogs {
                group.addTask {
                    await Self.convert(catalog: catalog, into: staging, logDirectory: logDirectory, environment: environment)
                }
            }
            for await converted in group {
                if let converted {
                    ArmadorLog.output.info("\(DocsBuildInvocation.convertedLine(module: converted))")
                }
            }
        }

        if let note = DocsBuildInvocation.warningsNote(count: Self.nonEmptyLogCount(in: logDirectory)) {
            ArmadorLog.output.info("\(note)")
        }
        try await merge(from: staging, environment: environment)
    }

    /// One `xcodebuild docbuild` of the workspace scheme, then the merge of the archives of modules
    /// with a catalog. A failed docbuild prints xcsift's TOON summary of its output and exits 1.
    func buildFull(root: URL, environment: [String: String]) async throws {
        let staging = try Self.makeStagingDirectory()
        defer {
            try? FileManager.default.removeItem(at: staging)
        }
        do {
            try await Shell.run("xcodebuild", DocsBuildInvocation.xcodebuildArguments(), environment: environment, stream: false)
        } catch let error as CommandError {
            try await Self.summarise(failedBuildLog: error.output, in: staging)
            throw ExitCode(1)
        }
        ArmadorLog.output.info("\(DocsBuildInvocation.buildSucceededLine)")

        let modules = DocsCatalogs.moduleNames(catalogPaths: DocsCatalogs.catalogPaths(root: root))
        let products = Self.productArchives(under: DocsBuildInvocation.productsDirectory)
        for archive in DocsBuildInvocation.archivesToMerge(products: products, modules: modules) {
            let destination = staging.appendingPathComponent(URL(fileURLWithPath: archive).lastPathComponent)
            try Self.remove(destination.path)
            try FileManager.default.copyItem(atPath: archive, toPath: destination.path)
        }
        try await merge(from: staging, environment: environment)
    }

    /// `docc merge` of every `.doccarchive` directory in `directory`, in glob order, replacing the
    /// merged archive; the no-archives line when there is none. A failed merge exits with docc's code.
    func merge(from directory: URL, environment: [String: String]) async throws {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        let archives = names
            .filter { $0.hasSuffix(".doccarchive") }
            .sorted(by: DocsCatalogs.order)
            .map { directory.appendingPathComponent($0).path }
            .filter { DocsCatalogs.isDirectory(URL(fileURLWithPath: $0), fileManager: .default) }
        guard !archives.isEmpty else {
            ArmadorLog.output.info("\(DocsBuildInvocation.nothingToMergeLine)")
            return
        }
        try Self.remove(DocsLayout.mergedArchive)
        do {
            try await Shell.run("xcrun", DocsBuildInvocation.mergeArguments(archives: archives), environment: environment)
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ docc merge failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
        ArmadorLog.output.info("\(DocsBuildInvocation.mergedLine(count: archives.count))")
    }
}
