//
//  GenerateInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The programs `armador generate` runs and their arguments: `tuist install` when the app declares
/// dependencies, `tuist cache warm` when asked for, `tuist generate`, then one `tuist dump` per manifest,
/// then `mise tasks ls`; the schemes are read from the files `tuist generate` wrote. ``GeneratePlan``
/// decides which of them a run launches. `--gather-only` runs neither install nor generate, so it needs
/// a workspace generated before.
public enum GenerateInvocation {
    /// The kinds of manifest `tuist dump` reads.
    public enum Manifest: String, Sendable {
        case project
        case workspace
        case config
    }

    /// `tuist`'s arguments to fetch the dependencies `Tuist/Package.swift` declares, for the manifests in
    /// `tuistDirectory` (absolute); `tuist generate` cannot load a package manifest before it.
    public static func installArguments(tuistDirectory: String) -> [String] {
        ["install", "--path", tuistDirectory]
    }

    /// Whether `tuist install` must run before `tuist generate`: the `Tuist/` folder serving the
    /// manifests in `tuistDirectory` (repository-relative) holds a `Package.swift`.
    public static func needsInstall(root: URL, tuistDirectory: String, fileManager: FileManager = .default) -> Bool {
        guard let tuist = TuistFolder.helpersFolder(root: root,
                                                    tuistDirectory: tuistDirectory,
                                                    fileManager: fileManager) else {
            return false
        }
        return fileManager.fileExists(atPath: root.appendingPathComponent(tuist + "/Package.swift").path)
    }

    /// `tuist`'s arguments to store the binaries of `cacheProfile`'s targets for the manifests in
    /// `tuistDirectory` (absolute).
    public static func warmArguments(tuistDirectory: String, cacheProfile: String) -> [String] {
        ["cache", "warm", "--cache-profile", cacheProfile, "--path", tuistDirectory]
    }

    /// `tuist`'s arguments to generate the workspace in `tuistDirectory` (absolute) without opening Xcode;
    /// with no `cacheProfile` the app's or Tuist's default applies.
    public static func generateArguments(tuistDirectory: String, cacheProfile: String? = nil) -> [String] {
        ["generate", "--no-open"] + (cacheProfile.map { ["--cache-profile", $0] } ?? []) + ["--path", tuistDirectory]
    }

    /// `tuist`'s arguments to print `manifest` in `directory` (absolute) as JSON on stdout.
    public static func dumpArguments(_ manifest: Manifest, directory: String) -> [String] {
        ["dump", manifest.rawValue, "--path", directory]
    }

    /// `swift`'s arguments to print the Swift package at `root` (absolute) as JSON on stdout; read-only,
    /// it resolves no dependency.
    public static func dumpPackageArguments(root: String) -> [String] {
        ["package", "--package-path", root, "dump-package"]
    }

    /// `mise`'s arguments to list the tasks of the repository at `root`, hidden ones included, as JSON.
    public static func taskListArguments(root: String) -> [String] {
        ["-C", root, "tasks", "ls", "--json", "--hidden"]
    }

    /// The lines `generate` stops with when the generated workspace holds no shared scheme: the schemes
    /// are read from Tuist's output, so the workspace must have been generated first.
    public static func missingSchemesLines(tuistDirectory: String, workspaceName: String) -> [String] {
        let workspace = (tuistDirectory.isEmpty ? "" : tuistDirectory + "/") + workspaceName + ".xcworkspace"
        return [
            "✗ \(workspace) holds no scheme under \(GatheredScheme.schemesFolder): armador reads the schemes "
                + "Tuist generated.",
            "  Run `mise run generate` (it runs `tuist generate`, then gathers the facts)."
        ]
    }

    /// The project folders of a workspace's `paths` (repository-relative), with a path holding a
    /// wildcard (`Projects/*`, `Projects/**`) replaced by every folder under its fixed part that holds
    /// a `Project.swift`, sorted.
    public static func expandProjectDirectories(_ paths: [String],
                                                root: URL,
                                                fileManager: FileManager = .default) -> [String] {
        paths.flatMap { path -> [String] in
            let parts = path.split(separator: "/")
            guard parts.contains(where: { $0.contains("*") }) else {
                return [path]
            }
            let fixed = parts.prefix { !$0.contains("*") }.joined(separator: "/")
            let base = root.appendingPathComponent(fixed)
            let found = (fileManager.enumerator(atPath: base.path)?.allObjects as? [String] ?? [])
                .filter { $0.hasSuffix("/Project.swift") || $0 == "Project.swift" }
                .map { relative -> String in
                    let folder = String(relative.dropLast("Project.swift".count)).trimmingCharacters(in: ["/"])
                    return [fixed, folder].filter { !$0.isEmpty }.joined(separator: "/")
                }
            return found.sorted()
        }
    }
}
