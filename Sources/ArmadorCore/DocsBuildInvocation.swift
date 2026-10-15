//
//  DocsBuildInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs [--articles-only]`: the merged archive both builds end in, and how each gets its
//  per-module archives.
//
//  - **Full** (the default): one `xcodebuild docbuild` of the workspace scheme into `build/docc`;
//    the `.doccarchive` products at most two levels under `Build/Products` whose name is a module
//    with a catalog are merged. A failed docbuild prints xcsift's TOON summary of its log.
//  - **Articles only**: `docc convert` of every catalog, all at once, each one's output in
//    `documentation/docc/logs/<Module>.log` (a non-empty log is a module that warned); no symbol
//    graph, no xcodebuild.
//
//  Either way the archives are merged with `docc merge` under a synthesized "ExampleApp" landing page
//  into `documentation/docc/merged.doccarchive`, replacing the previous one. docc is run through
//  `xcrun`, which finds the pinned Xcode's.
//

/// The commands and lines of the two `docs` builds.
public enum DocsBuildInvocation {
    /// The workspace scheme the full build doc-builds.
    public static let workspaceScheme = "ExampleApp-Workspace (ExampleApp Workspace)"
    /// Where the full build's products are searched for archives, relative to the repo root.
    public static let productsDirectory = DocsLayout.fullBuildDirectory + "/Build/Products"
    /// How many levels under ``productsDirectory`` an archive may sit.
    public static let productsSearchDepth = 2
    /// Where `--articles-only` keeps each module's `docc convert` output.
    public static let logDirectory = "documentation/docc/logs"
    /// The bundle identifier prefix a catalog without an `Info.plist` gets.
    public static let fallbackBundleIdentifierPrefix = "com.example."
    /// The landing page name `docc merge` synthesizes.
    public static let landingPageName = "ExampleApp"
    /// The line a successful full docbuild prints.
    public static let buildSucceededLine = "** BUILD DOCUMENTATION SUCCEEDED **"
    /// The line printed when there is nothing to merge.
    public static let nothingToMergeLine = "No archives to merge."
    /// The last line of a build: how to look at the result.
    public static let serveHintLine = "Run: mise run docs-serve"

    /// `xcodebuild`'s arguments for the full build.
    public static func xcodebuildArguments() -> [String] {
        DocsLayout.docbuildArguments(scheme: workspaceScheme, derivedDataPath: DocsLayout.fullBuildDirectory)
    }

    /// xcsift's arguments to summarise a failed full build's log.
    public static func xcsiftArguments() -> [String] {
        ["-f", "toon"]
    }

    /// `xcrun`'s arguments to convert `catalog` (the catalog's path) for `module` into `output`.
    public static func convertArguments(catalog: String, module: String, output: String) -> [String] {
        [
            "docc", "convert", catalog,
            "--output-path", output,
            "--fallback-bundle-identifier", fallbackBundleIdentifierPrefix + module,
            "--fallback-bundle-version", "1.0"
        ]
    }

    /// `xcrun`'s arguments to merge `archives` into the merged archive.
    public static func mergeArguments(archives: [String]) -> [String] {
        ["docc", "merge"] + archives + [
            "--output-path", DocsLayout.mergedArchive,
            "--synthesized-landing-page-name", landingPageName
        ]
    }

    /// The archives worth merging out of the full build's `products` (paths ending `.doccarchive`):
    /// those whose name is one of `modules`, sorted by path. A dependency's archive is left out.
    public static func archivesToMerge(products: [String], modules: [String]) -> [String] {
        let wanted = Set(modules)
        return products
            .filter { wanted.contains(DocsCatalogs.moduleName(catalogPath: $0)) }
            .sorted(by: DocsCatalogs.order)
    }

    /// The headline of a build.
    public static func headline(articlesOnly: Bool) -> String {
        articlesOnly
            ? "Building documentation (articles-only, no xcodebuild)..."
            : "Building documentation (full)..."
    }

    /// The line for one converted catalog.
    public static func convertedLine(module: String) -> String {
        "  Converted: \(module)"
    }

    /// The note for `count` modules whose conversion printed anything; `nil` when none did.
    public static func warningsNote(count: Int) -> String? {
        count > 0 ? "Note: \(count) module(s) emitted warnings. See \(logDirectory)/" : nil
    }

    /// The line after a merge of `count` archives.
    public static func mergedLine(count: Int) -> String {
        "Merged \(count) modules → \(DocsLayout.mergedArchive)"
    }
}
