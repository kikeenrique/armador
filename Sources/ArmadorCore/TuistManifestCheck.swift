//
//  TuistManifestCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The compiler pass over the Tuist manifests that `armador manifest-check` runs: the zero-warnings
/// policy for the files `tuist generate` compiles with every warning suppressed.
///
/// Tuist has no command that compiles a manifest and reports its warnings, so the check type-checks
/// them itself, against the `ProjectDescription` module Tuist ships beside its own executable and the
/// `PackageDescription` module of the active toolchain, with `-warnings-as-errors`; a step that prints
/// anything has its output read by `xcsift -W -E`, which fails on a warning the flag does not promote. Pure: the file
/// system is injected. `specs/build-and-commands.md` § Style, docs, housekeeping (the manifest check).
public struct TuistManifestCheck: Sendable, Equatable {
    /// One compiler run: what it checks, for the report, and the `swiftc` arguments after `swiftc`.
    public struct Step: Sendable, Equatable {
        /// The files it checks, as the report names them.
        public let name: String

        /// The arguments that follow `xcrun swiftc`.
        public let arguments: [String]

        public init(name: String, arguments: [String]) {
            self.name = name
            self.arguments = arguments
        }
    }

    /// `Tuist/Package.swift` and the `swift-tools-version` it declares.
    public struct PackageManifest: Sendable, Equatable {
        /// The manifest's path, relative to the repo root.
        public let path: String

        /// Its `// swift-tools-version:` value, which sets its language mode and API level.
        public let toolsVersion: String

        public init(path: String, toolsVersion: String) {
            self.path = path
            self.toolsVersion = toolsVersion
        }
    }

    /// Where the helper sources live with everything at the root; Tuist builds them into the
    /// `ProjectDescriptionHelpers` module. ``TuistManifestCheckFiles`` finds them in any layout.
    public static let helpersDirectory = "Tuist/ProjectDescriptionHelpers"

    /// The module Tuist builds the helpers into, which the other manifests import.
    public static let helpersModule = "ProjectDescriptionHelpers"

    /// The top-level manifests Tuist reads, when present, with everything at the root.
    public static let rootManifestCandidates = ["Project.swift", "Workspace.swift", "Tuist.swift"]

    /// The SwiftPM manifest Tuist reads for the external dependencies, when present, with everything at
    /// the root.
    public static let packageManifestPath = "Tuist/Package.swift"

    /// The compile condition Tuist sets when it reads `Tuist/Package.swift` for its `PackageSettings`.
    public static let tuistCondition = "TUIST"

    /// `xcsift` over each step's combined output: warnings listed (`-w`), a warning fails (`-W`), an
    /// error exits non-zero (`-E`), and a clean step prints nothing (`-q`).
    public static let xcsiftArguments = ["-w", "-W", "-E", "-f", "toon", "-q"]

    /// The directory holding Tuist's `ProjectDescription.framework`.
    public let projectDescriptionDirectory: String

    /// The toolchain directory holding `PackageDescription.swiftmodule`.
    public let packageDescriptionDirectory: String

    /// Where the helpers' module is written for the other manifests to import.
    public let moduleDirectory: String

    /// The folder of helper sources, repository-relative, which names the helpers step.
    public let helpersFolder: String

    /// The helper sources, sorted.
    public let helperFiles: [String]

    /// The top-level manifests present, in ``TuistManifestCheckFiles`` order.
    public let rootManifests: [String]

    /// The `Tuist/` folder's `Package.swift`, when present.
    public let packageManifest: PackageManifest?

    /// The compiler runs, helpers first: the other manifests import the module that step writes, so a
    /// failed helpers step leaves them nothing current to import.
    public var steps: [Step] {
        let hasHelpers = !helperFiles.isEmpty
        let helpersImport = hasHelpers ? ["-I", moduleDirectory] : []
        var steps: [Step] = []
        if hasHelpers {
            steps.append(Step(name: helpersFolder,
                              arguments: common(swiftVersion: "6") + [
                                  "-module-name", Self.helpersModule,
                                  "-parse-as-library",
                                  "-emit-module",
                                  "-emit-module-path", "\(moduleDirectory)/\(Self.helpersModule).swiftmodule"
                              ] + helperFiles))
        }
        for manifest in rootManifests {
            steps.append(Step(name: manifest,
                              arguments: common(swiftVersion: "6") + ["-typecheck"] + helpersImport + [manifest]))
        }
        if let packageManifest {
            let package = common(swiftVersion: Self.swiftVersion(forToolsVersion: packageManifest.toolsVersion)) + [
                "-typecheck",
                "-I", packageDescriptionDirectory,
                "-package-description-version", packageManifest.toolsVersion
            ]
            // SwiftPM reads the file without the condition, Tuist with it; each sees different code.
            steps.append(Step(name: packageManifest.path, arguments: package + [packageManifest.path]))
            steps.append(Step(name: "\(packageManifest.path) (-D \(Self.tuistCondition))",
                              arguments: package + ["-D", Self.tuistCondition] + helpersImport + [packageManifest.path]))
        }
        return steps
    }

    public init(projectDescriptionDirectory: String,
                packageDescriptionDirectory: String,
                moduleDirectory: String,
                helpersFolder: String = TuistManifestCheck.helpersDirectory,
                helperFiles: [String],
                rootManifests: [String],
                packageManifest: PackageManifest?) {
        self.projectDescriptionDirectory = projectDescriptionDirectory
        self.packageDescriptionDirectory = packageDescriptionDirectory
        self.moduleDirectory = moduleDirectory
        self.helpersFolder = helpersFolder
        self.helperFiles = helperFiles.sorted()
        self.rootManifests = rootManifests
        self.packageManifest = packageManifest
    }

    /// Whether a step's compiler run goes to xcsift: a failed run or any output does; a successful run
    /// that printed nothing is a pass, and xcsift refuses empty input anyway.
    public static func needsXcsift(compiled: Bool, output: String) -> Bool {
        !compiled || !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The language mode SwiftPM compiles a manifest in: Swift 6 from tools version 6, else Swift 5.
    public static func swiftVersion(forToolsVersion toolsVersion: String) -> String {
        let major = Int(toolsVersion.prefix { $0.isNumber }) ?? 0
        return major >= 6 ? "6" : "5"
    }

    /// The version of the first `// swift-tools-version:` line of a SwiftPM manifest, or `nil`.
    public static func toolsVersion(in text: String) -> String? {
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("//") else {
                continue
            }
            let comment = trimmed.dropFirst(2).trimmingCharacters(in: .whitespaces)
            guard comment.lowercased().hasPrefix("swift-tools-version:") else {
                continue
            }
            let value = comment.dropFirst("swift-tools-version:".count)
                .trimmingCharacters(in: .whitespaces)
                .prefix { $0 != ";" && !$0.isWhitespace }
            return value.isEmpty ? nil : String(value)
        }
        return nil
    }

    /// The directory Tuist's `ProjectDescription.framework` sits in: beside the `tuist` executable,
    /// links resolved, which is where a Tuist release puts it and where Tuist itself looks.
    public static func projectDescriptionDirectory(tuistExecutable: String?,
                                                   resolve: (String) -> String = resolvedPath,
                                                   fileExists: (String) -> Bool = exists) throws(TuistManifestCheckError)
        -> String {
        guard let tuistExecutable else {
            throw .tuistNotOnPath
        }
        let directory = (resolve(tuistExecutable) as NSString).deletingLastPathComponent
        let module = "\(directory)/ProjectDescription.framework/Modules/ProjectDescription.swiftmodule"
        guard fileExists(module) else {
            throw .projectDescriptionMissing(expected: module)
        }
        return directory
    }

    /// The toolchain's `PackageDescription` directory, from the path of its `swiftc`
    /// (`<toolchain>/usr/bin/swiftc` → `<toolchain>/usr/lib/swift/pm/ManifestAPI`).
    public static func packageDescriptionDirectory(swiftc: String,
                                                   fileExists: (String) -> Bool = exists) throws(TuistManifestCheckError)
        -> String {
        let bin = (swiftc.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).deletingLastPathComponent
        let usr = (bin as NSString).deletingLastPathComponent
        let directory = "\(usr)/lib/swift/pm/ManifestAPI"
        guard fileExists("\(directory)/PackageDescription.swiftmodule") else {
            throw .packageDescriptionMissing(expected: directory)
        }
        return directory
    }

    /// `path` with every symbolic link resolved (Foundation's, available on Linux too).
    public static func resolvedPath(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    }

    /// Whether anything exists at `path`.
    public static func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    /// The flags every step shares: the language mode, warnings as errors, and Tuist's framework.
    func common(swiftVersion: String) -> [String] {
        ["-swift-version", swiftVersion, "-warnings-as-errors", "-F", projectDescriptionDirectory]
    }
}
