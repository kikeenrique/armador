//
//  DocsLayout.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The DocC tasks' paths, relative to the repo root, and their shared docbuild argv.
public enum DocsLayout {
    /// The merged archive `docs` produces and `docs-serve` / `docs-export` read.
    public static let mergedArchive = "documentation/docc/merged.doccarchive"
    /// The static site `docs-export` writes.
    public static let site = "documentation/docc/site"
    /// The full build's DerivedData, its own rather than the workspace's standard one, because `docs`
    /// reads the archives back from a fixed path below it (``DocsBuildInvocation/productsDirectory``)
    /// without asking xcodebuild where its products went, and `--clean` deletes it as a whole.
    public static let fullBuildDirectory = "build/docc"
    /// What `--clean` deletes, in this order.
    public static let cleanedPaths = [mergedArchive, site, fullBuildDirectory]
    /// The workspace every docbuild names explicitly, because auto-detection aborts as ambiguous when a
    /// stray `Manifests.xcworkspace` from `tuist edit` is present. Relative to the repository root,
    /// inside the Tuist folder (``WorkspaceLocation``).
    public static let workspace = WorkspaceLocation.workspacePath()
    /// The one destination every docbuild uses, so a symbol compiled only for another platform is
    /// absent from the graph a link resolves against.
    public static let destination = "generic/platform=iOS Simulator"
    /// The destination a Swift package's check builds for: the Mac, where a command-line package
    /// builds, and a destination that needs no simulator runtime.
    public static let packageDestination = "generic/platform=macOS"
    /// The directory the catalogs are found under: the modules folder (``ModulesLocation``).
    public static let projectsDirectory = ModulesLocation.directory

    /// `xcodebuild docbuild` of `scheme` into `derivedDataPath`, before any build setting.
    public static func docbuildArguments(scheme: String,
                                         derivedDataPath: String,
                                         workspace: String = workspace) -> [String] {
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
