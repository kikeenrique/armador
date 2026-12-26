//
//  CodeStyleCheckInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The files and the argv of the tools `code-style-check` runs. Its paths and its SwiftFormat settings
/// are those of ``CodeStyleFixInvocation``, so the check reads what the fix writes.
public enum CodeStyleCheckInvocation {
    /// The app's lint file, relative to the repo root.
    public static let swiftLintConfiguration = ".swiftlint.yml"

    /// The tools the check runs, which the repository pins in its `mise.toml`.
    public static let tools = ["swiftformat", "swiftlint"]

    private static let lintArguments = [
        "lint", "--strict", "--quiet", "--config", swiftLintConfiguration, "--force-exclude"
    ]

    /// One line per tool of ``tools`` that `isInstalled` does not find.
    public static func missingToolLines(isInstalled: (String) -> Bool) -> [String] {
        tools.filter { !isInstalled($0) }.map { tool in
            "✗ code-style-check: \(tool) is not on PATH — pin it under [tools] in mise.toml and run `mise install`"
        }
    }

    /// SwiftFormat's arguments for the check: those of the fix, `fixArguments`, changing no file.
    public static func swiftFormatArguments(fixArguments: [String]) -> [String] {
        ["--lint"] + fixArguments
    }

    /// The Swift files under `paths`, repository-relative and sorted, split in the ones the full rule set
    /// reads and the manifests, which get the custom rules alone.
    ///
    /// SwiftLint is given files and not folders: it reads a hidden folder, such as `.build`, below a
    /// folder it is given, and has no option to leave one out. The files are the header step's, which skips
    /// `.build`, `Derived` and `tmp` at any depth.
    public static func lintFiles(in paths: [String],
                                 root: URL,
                                 manifests: TuistManifestPaths,
                                 package: GatheredPackage?,
                                 nestedPackages: [String]) throws(CodeStyleHeaderError)
        -> (sources: [String], manifests: [String]) {
        let files = try CodeStyleHeaders.swiftFiles(in: paths, root: root).map {
            CodeStyleHeaders.relativePath($0, root: root)
        }
        return split(files: files, manifests: manifests, package: package, nestedPackages: nestedPackages)
    }

    /// `files` split in sources and manifests: in a Swift package its `Package.swift`, in an app the Tuist
    /// manifests and the `Package.swift` of each nested package.
    static func split(files: [String],
                      manifests: TuistManifestPaths,
                      package: GatheredPackage?,
                      nestedPackages: [String]) -> (sources: [String], manifests: [String]) {
        let packageManifests = Set(nestedPackages.map { "\($0)/\(GatheredPackage.manifest)" })
        let isManifest = { (path: String) in
            package == nil
                ? manifests.isManifest(path) || packageManifests.contains(path)
                : path == GatheredPackage.manifest
        }
        return (files.filter { !isManifest($0) }, files.filter(isManifest))
    }

    /// SwiftLint's arguments for the full rule set over `files`.
    public static func sourceLintArguments(files: [String]) -> [String] {
        lintArguments + files
    }

    /// SwiftLint's arguments for the custom rules `rules` alone over the manifests `files`.
    ///
    /// Each rule is named because `--only-rule custom_rules` selects nothing, silently. Every custom rule
    /// is: SwiftLint applies a rule's own `included:` and `excluded:` here too, so one that is not for
    /// manifests leaves them out by itself.
    public static func manifestLintArguments(files: [String], rules: [String]) -> [String] {
        lintArguments + rules.flatMap { ["--only-rule", $0] } + files
    }
}
