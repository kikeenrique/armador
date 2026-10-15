//
//  DocsLayout.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Where the DocC tasks read and write, relative to the repo root (armador runs them from it), and
//  the `xcodebuild docbuild` line the full build and `--check` share. Everything under
//  `documentation/docc/` and `build/` is generated and gitignored.
//
//  `-workspace` is explicit: with only `-scheme`, xcodebuild picks the container by scanning the
//  directory, and a stray `Manifests.xcworkspace` (left by `tuist edit`) makes it abort as ambiguous
//  before it emits a single diagnostic. The destination is the generic iOS Simulator, so a symbol
//  compiled only for another platform is absent from the graph a link resolves against.
//

/// The DocC tasks' paths and their shared docbuild argv.
public enum DocsLayout {
    /// The merged archive `docs` produces and `docs-serve` / `docs-export` read.
    public static let mergedArchive = "documentation/docc/merged.doccarchive"
    /// The static site `docs-export` writes.
    public static let site = "documentation/docc/site"
    /// The full build's DerivedData.
    public static let fullBuildDirectory = "build/docc"
    /// What `--clean` deletes, in this order.
    public static let cleanedPaths = [mergedArchive, site, fullBuildDirectory]
    /// The workspace every docbuild names.
    public static let workspace = "ExampleApp.xcworkspace"
    /// The one destination every docbuild uses.
    public static let destination = "generic/platform=iOS Simulator"
    /// The directory the catalogs are found under.
    public static let projectsDirectory = "Projects"

    /// `xcodebuild docbuild` of `scheme` into `derivedDataPath`, before any build setting.
    public static func docbuildArguments(scheme: String, derivedDataPath: String) -> [String] {
        [
            "docbuild",
            "-workspace", workspace,
            "-scheme", scheme,
            "-destination", destination,
            "-derivedDataPath", derivedDataPath
        ]
    }

    /// The `Completed in <n> seconds` line every run of `docs` ends with.
    public static func completedLine(seconds: Int) -> String {
        "Completed in \(seconds) seconds"
    }
}
