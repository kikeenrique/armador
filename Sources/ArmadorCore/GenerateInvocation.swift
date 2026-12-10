//
//  GenerateInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The programs `armador generate` runs and their arguments: `tuist generate`, then one `tuist dump`
/// per manifest, then `mise tasks ls`. The dumps need no installed dependencies, so `--gather-only`
/// works on a fresh checkout.
public enum GenerateInvocation {
    /// The kinds of manifest `tuist dump` reads.
    public enum Manifest: String, Sendable {
        case project
        case workspace
        case config
    }

    /// `tuist`'s arguments to generate the workspace in `tuistDirectory` (absolute) without opening Xcode.
    public static func generateArguments(tuistDirectory: String) -> [String] {
        ["generate", "--no-open", "--path", tuistDirectory]
    }

    /// `tuist`'s arguments to print `manifest` in `directory` (absolute) as JSON on stdout.
    public static func dumpArguments(_ manifest: Manifest, directory: String) -> [String] {
        ["dump", manifest.rawValue, "--path", directory]
    }

    /// `mise`'s arguments to list the tasks of the repository at `root`, hidden ones included, as JSON.
    public static func taskListArguments(root: String) -> [String] {
        ["-C", root, "tasks", "ls", "--json", "--hidden"]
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
