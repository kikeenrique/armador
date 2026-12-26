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

    /// The app's own SwiftFormat configuration, relative to the repo root; it only adds to the shared one.
    public static let appSwiftFormatConfiguration = ".swift-format"
    /// The directories SwiftFormat never touches, as its `--exclude` list, with a root `Tuist/` folder.
    public static let swiftFormatExclusions = swiftFormatExclusions(tuistFolder: "Tuist")

    /// The `--exclude` list of a Swift package, whose fetched packages sit in the root `.build`.
    public static let packageSwiftFormatExclusions = ".build,\(generatedSourcesExclusion),tmp"

    /// Tuist's generated sources, as a glob: Tuist writes a `Derived/` folder inside each project's
    /// folder, and SwiftFormat matches a bare `Derived` only at the top level, while `**/` also matches
    /// no folder at all.
    public static let generatedSourcesExclusion = "**/Derived"

    /// The default paths, with the modules folder (`Projects` by default) first, then the manifests where
    /// `manifests` places them (``TuistManifestPaths/codeStyleDefaultPaths(modulesDirectory:)``).
    public static func defaultPaths(modulesDirectory: String = ModulesLocation.directory,
                                    manifests: TuistManifestPaths = .rootLayout) -> [String] {
        manifests.codeStyleDefaultPaths(modulesDirectory: modulesDirectory)
    }

    /// The folders of `folders`, repository-relative, that no path of `paths` holds, each once: the source
    /// folder of a target that sits outside the modules folder, such as a root `Sources`. The root itself and
    /// a folder outside the repository are left out: neither can be read without reading what is not the
    /// app's own.
    public static func foldersOutside(_ paths: [String], among folders: [String]) -> [String] {
        var outside: [String] = []
        for folder in Set(folders).sorted() {
            guard !folder.isEmpty, folder != ".", !folder.hasPrefix("/"), !folder.hasPrefix("..") else {
                continue
            }
            if !(paths + outside).contains(where: { folder == $0 || folder.hasPrefix($0 + "/") }) {
                outside.append(folder)
            }
        }
        return outside
    }

    /// The `--exclude` list for the `Tuist/` folder at `tuistFolder`, whose `.build` holds fetched packages.
    public static func swiftFormatExclusions(tuistFolder: String) -> String {
        "\(tuistFolder)/.build,\(generatedSourcesExclusion),tmp"
    }

    /// SwiftFormat's `--config` value: the shared settings, then the app's root `.swift-format` when
    /// `appFileExists`. SwiftFormat merges the files in order and the later one wins on an option both
    /// set, so ``SwiftFormatConfigCheck`` refuses an app's file that repeats a shared one.
    public static func swiftFormatConfiguration(appFileExists: Bool) -> String {
        appFileExists
            ? "\(SupportFiles.swiftFormatPath),\(appSwiftFormatConfiguration)"
            : SupportFiles.swiftFormatPath
    }

    /// `paths`, or `defaults` when it is empty.
    public static func paths(_ arguments: [String], defaults: [String] = defaultPaths) -> [String] {
        arguments.isEmpty ? defaults : arguments
    }

    /// `swiftformat`'s arguments, excluding the `.build` of the `Tuist/` folder at `tuistFolder`, with the
    /// app's own settings read after the shared ones when `appConfigurationExists`.
    public static func swiftFormatArguments(paths: [String],
                                            tuistFolder: String = "Tuist",
                                            appConfigurationExists: Bool) -> [String] {
        swiftFormatArguments(paths: paths,
                             exclusions: swiftFormatExclusions(tuistFolder: tuistFolder),
                             appConfigurationExists: appConfigurationExists)
    }

    /// `swiftformat`'s arguments for a Swift package, excluding its root `.build`, with the app's own
    /// settings read after the shared ones when `appConfigurationExists`.
    public static func packageSwiftFormatArguments(paths: [String], appConfigurationExists: Bool) -> [String] {
        swiftFormatArguments(paths: paths,
                             exclusions: packageSwiftFormatExclusions,
                             appConfigurationExists: appConfigurationExists)
    }

    static func swiftFormatArguments(paths: [String], exclusions: String, appConfigurationExists: Bool) -> [String] {
        ["--config", swiftFormatConfiguration(appFileExists: appConfigurationExists)]
            + paths + ["--exclude", exclusions, "--cache", "ignore"]
    }
}
