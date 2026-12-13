//
//  CodeStyleFixInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The paths and the SwiftFormat argv of `code-style-fix`, which runs SwiftFormat after the header
/// fix (``CodeStyleHeaders``).
public enum CodeStyleFixInvocation {
    /// The paths fixed when none is given — the same list `code-style-check` verifies.
    public static let defaultPaths = defaultPaths()

    /// The SwiftFormat configuration, relative to the repo root.
    public static let swiftFormatConfiguration = ".swift-format"
    /// The directories SwiftFormat never touches, as its `--exclude` list, with a root `Tuist/` folder.
    public static let swiftFormatExclusions = swiftFormatExclusions(tuistFolder: "Tuist")

    /// The `--exclude` list of a Swift package, whose fetched packages sit in the root `.build`.
    public static let packageSwiftFormatExclusions = ".build,Derived,tmp"

    /// The default paths, with the modules folder (`Projects` by default) first, then the manifests where
    /// `manifests` places them (``TuistManifestPaths/codeStyleDefaultPaths(modulesDirectory:)``).
    public static func defaultPaths(modulesDirectory: String = ModulesLocation.directory,
                                    manifests: TuistManifestPaths = .rootLayout) -> [String] {
        manifests.codeStyleDefaultPaths(modulesDirectory: modulesDirectory)
    }

    /// The `--exclude` list for the `Tuist/` folder at `tuistFolder`, whose `.build` holds fetched packages.
    public static func swiftFormatExclusions(tuistFolder: String) -> String {
        "\(tuistFolder)/.build,Derived,tmp"
    }

    /// `paths`, or `defaults` when it is empty.
    public static func paths(_ arguments: [String], defaults: [String] = defaultPaths) -> [String] {
        arguments.isEmpty ? defaults : arguments
    }

    /// `swiftformat`'s arguments, excluding the `.build` of the `Tuist/` folder at `tuistFolder`.
    public static func swiftFormatArguments(paths: [String], tuistFolder: String = "Tuist") -> [String] {
        swiftFormatArguments(paths: paths, exclusions: swiftFormatExclusions(tuistFolder: tuistFolder))
    }

    /// `swiftformat`'s arguments for a Swift package, excluding its root `.build`.
    public static func packageSwiftFormatArguments(paths: [String]) -> [String] {
        swiftFormatArguments(paths: paths, exclusions: packageSwiftFormatExclusions)
    }

    static func swiftFormatArguments(paths: [String], exclusions: String) -> [String] {
        ["--config", swiftFormatConfiguration] + paths + ["--exclude", exclusions, "--cache", "ignore"]
    }
}
