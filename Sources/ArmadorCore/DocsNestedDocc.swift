//
//  DocsNestedDocc.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// How `docs --check` doc-builds the modules of a Swift package nested in an app (``DocsNestedPackage``):
/// `swift package dump-symbol-graph` once per package, then `docc convert` once per catalogued module,
/// fed only that module's own symbol graphs.
///
/// xcodebuild is no way here: started in a package folder that also holds an Xcode project (one Tuist
/// generates for a local package), it builds the project instead of the package, and the app's
/// workspace lists no scheme for the package's modules. Since only the module's own graphs reach DocC,
/// a dependency's DocC is never judged, and `DOCC_SKIP_TARGETS` plays no part.
public enum DocsNestedDocc {
    /// The prefix of the line `dump-symbol-graph` prints to say where it wrote the graphs.
    static let writtenPrefix = "Files written to "

    /// The name of the folder SwiftPM writes the symbol graphs into, under the package's `.build`.
    static let symbolGraphFolderName = "symbolgraph"

    /// The line added to a `dump-symbol-graph` output that exited 0 but left no symbol-graph folder to
    /// find, which fails the package as a failed build does.
    public static let missingGraphsLine = "error: no symbol-graph folder named by the output or found under .build"

    /// `swift`'s arguments that build the package in `packageFolder` for the host Mac and write its
    /// modules' public symbol graphs.
    public static func dumpSymbolGraphArguments(packageFolder: String) -> [String] {
        ["package", "--package-path", packageFolder, "dump-symbol-graph", "--minimum-access-level", "public"]
    }

    /// The folder `dump-symbol-graph` names in its `output` as the one it wrote the graphs into; nil when
    /// no line names one. A relative folder is taken from `packageFolder`.
    public static func symbolGraphFolder(fromOutput output: String, packageFolder: String) -> String? {
        let lines = output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard let line = lines.last(where: { $0.hasPrefix(writtenPrefix) }) else {
            return nil
        }
        let named = String(line.dropFirst(writtenPrefix.count))
        guard !named.isEmpty else {
            return nil
        }
        return named.hasPrefix("/") ? named : packageFolder + "/" + named
    }

    /// The places, relative to the package's folder, where SwiftPM writes the symbol graphs when its output
    /// names none, in the order they are tried: `.build/out/symbolgraph`, then `.build/<entry>/symbolgraph`
    /// for each of `buildEntries`, the names in the package's `.build` (a triple such as
    /// `arm64-apple-macosx`), sorted. The place differs between SwiftPM versions and build systems.
    public static func fallbackSymbolGraphFolders(buildEntries: [String]) -> [String] {
        let triples = buildEntries.filter { $0 != "out" && !$0.hasPrefix(".") }.sorted()
        return (["out"] + triples).map { ".build/\($0)/\(symbolGraphFolderName)" }
    }

    /// The files among `fileNames` that hold `module`'s own symbol graphs: `<module>.symbols.json` and the
    /// extension graphs `<module>@<Other>.symbols.json`, sorted. Another module's graph, a dependency's
    /// included, is left out, so its DocC is never judged with this module's.
    public static func moduleGraphFiles(module: String, in fileNames: [String]) -> [String] {
        let suffix = ".symbols.json"
        let own = fileNames.filter { name in
            name == module + suffix || (name.hasPrefix(module + "@") && name.hasSuffix(suffix))
        }
        return own.sorted()
    }

    /// The check's folder for the nested package in `folder`, under the check's own directory
    /// (``DocsCheckInvocation/buildDirectory``): absolute, one per package.
    public static func packageDirectory(root: URL, folder: String) -> URL {
        root.appendingPathComponent(DocsCheckInvocation.buildDirectory).appendingPathComponent(folder)
    }

    /// The folder that holds only `module`'s graphs, the one DocC reads.
    public static func graphDirectory(root: URL, folder: String, module: String) -> URL {
        packageDirectory(root: root, folder: folder).appendingPathComponent("symbol-graphs").appendingPathComponent(module)
    }

    /// The archive DocC writes for `module`.
    public static func archivePath(root: URL, folder: String, module: String) -> URL {
        packageDirectory(root: root, folder: folder).appendingPathComponent("\(module).doccarchive")
    }

    /// The bundle identifier DocC falls back to for `module` when its catalog sets none: derived from the
    /// module's name alone, so it is stable and carries no app value.
    public static func bundleIdentifier(module: String) -> String {
        "docc-check.\(module)"
    }

    /// `xcrun`'s arguments that convert `catalog` for `module` with warnings as errors, reading the graphs
    /// in `graphDirectory` and writing the archive at `outputPath`. Without a catalog (a module named on
    /// the command line that has none), DocC judges the graphs' own documentation comments alone.
    public static func doccConvertArguments(catalog: String?,
                                            module: String,
                                            graphDirectory: String,
                                            outputPath: String) -> [String] {
        ["docc", "convert"] + (catalog.map { [$0] } ?? []) + [
            "--fallback-display-name", module,
            "--fallback-bundle-identifier", bundleIdentifier(module: module),
            "--additional-symbol-graph-dir", graphDirectory,
            "--output-path", outputPath,
            "--warnings-as-errors"
        ]
    }

    /// The verdict on each of `modules` when their package's `dump-symbol-graph` exited `status` with
    /// `log`: every module fails, and the build's errors and tail are shown once, under the first.
    public static func buildFailedVerdicts(modules: [String], log: String, status: Int32) -> [DocsCheckVerdict] {
        let lines = DocsCheckLog.errorLines(in: log) + DocsCheckLog.tail(of: log)
        return modules.indices.map { index in
            .packageBuildFailed(status: status, lines: index == 0 ? lines : [], first: index == 0)
        }
    }
}
