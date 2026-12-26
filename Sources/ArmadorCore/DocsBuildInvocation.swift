//
//  DocsBuildInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The commands and lines of the two `docs` builds — the full docbuild and `--articles-only` — and
/// the merge both end in.
///
/// See `specs/docc-documentation.md` § Tasks.
public enum DocsBuildInvocation {
    /// Where the full build's products are searched for archives, relative to the repo root.
    public static let productsDirectory = DocsLayout.fullBuildDirectory + "/Build/Products"
    /// How many levels under ``productsDirectory`` an archive may sit.
    public static let productsSearchDepth = 2
    /// Where `--articles-only` keeps each module's `docc convert` output; a non-empty log is a module
    /// that warned.
    public static let logDirectory = "documentation/docc/logs"
    /// The bundle identifier prefix a catalog without an `Info.plist` gets: the app's own.
    public static let fallbackBundleIdentifierPrefix = AppIdentity.bundleIdentifierPrefix
    /// The landing page name `docc merge` synthesizes.
    public static let landingPageName = AppIdentity.name
    /// The line a successful full docbuild prints.
    public static let buildSucceededLine = "** BUILD DOCUMENTATION SUCCEEDED **"
    /// The line printed when there is nothing to merge.
    public static let nothingToMergeLine = "No archives to merge."
    /// The last line of a build: how to look at the result. It names armador's own command, which every
    /// app has, rather than a mise task an app may not define.
    public static let serveHintLine = "Run: armador docs-serve"

    /// The workspace scheme the full build doc-builds, as Xcode lists it: `<name>-Workspace`, followed by
    /// ` (<name> Workspace)` when a project in `context` holds a scheme of the same name.
    public static func workspaceScheme(in context: AppContext = AppContextStore.current) -> String {
        let scheme = context.name + "-Workspace"
        return context.projectSchemes.contains(scheme) ? "\(scheme) (\(context.name) Workspace)" : scheme
    }

    /// `xcodebuild`'s arguments for the full build, its scheme named from `context`.
    public static func xcodebuildArguments(context: AppContext = AppContextStore.current) -> [String] {
        DocsLayout.docbuildArguments(scheme: workspaceScheme(in: context), derivedDataPath: DocsLayout.fullBuildDirectory)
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
