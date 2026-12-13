//
//  TuistManifestCheckFiles.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The files `armador manifest-check` type-checks, found without gathered facts and without running
/// Tuist, so the check works before a first `generate`: the Tuist folder (``TuistFolder/locate(root:fileManager:)``),
/// the `Tuist/` folder serving it (``TuistFolder/helpersFolder(root:tuistDirectory:fileManager:)``), and
/// the manifests present. Paths are repository-relative.
///
/// With the manifests at the root, the files are the ones the check has always read: `Project.swift`,
/// `Workspace.swift` and `Tuist.swift` at the root, the helpers and `Package.swift` under `Tuist/`. With
/// the manifests one folder down, the workspace's project list is a Swift expression only Tuist can
/// evaluate, so every `Project.swift` in the Tuist folder and one level below it is checked.
public struct TuistManifestCheckFiles: Sendable, Equatable {
    /// The folder of helper sources Tuist builds into `ProjectDescriptionHelpers`.
    public let helpersDirectory: String

    /// The top-level manifests present: the Tuist folder's `Project.swift` and `Workspace.swift`, each
    /// project's `Project.swift` one level below it, and `Tuist.swift` beside the `Tuist/` folder.
    public let rootManifests: [String]

    /// Where `Package.swift` sits under the `Tuist/` folder (present or not).
    public let packageManifestPath: String

    public init(helpersDirectory: String, rootManifests: [String], packageManifestPath: String) {
        self.helpersDirectory = helpersDirectory
        self.rootManifests = rootManifests
        self.packageManifestPath = packageManifestPath
    }

    /// The files under `root`. A repository whose Tuist folder cannot be located (no marker, or several
    /// candidates) is read as the root layout, as the check read every repository before.
    public static func locate(root: URL, fileManager: FileManager = .default) -> TuistManifestCheckFiles {
        let tuistDirectory = (try? TuistFolder.locate(root: root, fileManager: fileManager)) ?? ""
        func exists(_ path: String) -> Bool {
            fileManager.fileExists(atPath: root.appendingPathComponent(path).path)
        }
        guard !tuistDirectory.isEmpty else {
            return TuistManifestCheckFiles(
                helpersDirectory: TuistManifestCheck.helpersDirectory,
                rootManifests: TuistManifestCheck.rootManifestCandidates.filter(exists),
                packageManifestPath: TuistManifestCheck.packageManifestPath
            )
        }
        let paths = TuistManifestPaths(
            tuistDirectory: tuistDirectory,
            tuistFolder: TuistFolder.helpersFolder(root: root, tuistDirectory: tuistDirectory, fileManager: fileManager)
        )
        let below = projectFolders(below: tuistDirectory, root: root, fileManager: fileManager)
            .map { TuistManifestPaths.path("Project.swift", in: $0) }
        let candidates = [
            TuistManifestPaths.path("Project.swift", in: tuistDirectory),
            TuistManifestPaths.path("Workspace.swift", in: tuistDirectory)
        ]
            + below + [paths.configManifest]
        var seen: Set<String> = []
        return TuistManifestCheckFiles(
            helpersDirectory: paths.helpersFolder,
            rootManifests: candidates.filter { exists($0) && seen.insert($0).inserted },
            packageManifestPath: paths.tuistFolderPath + "/Package.swift"
        )
    }

    /// The folders one level below `tuistDirectory` holding a `Project.swift`, sorted, skipping hidden
    /// folders and the ones ``TuistFolder/skipped`` names.
    static func projectFolders(below tuistDirectory: String, root: URL, fileManager: FileManager) -> [String] {
        let base = tuistDirectory.isEmpty ? root : root.appendingPathComponent(tuistDirectory)
        let names = (try? fileManager.contentsOfDirectory(atPath: base.path)) ?? []
        return names.sorted()
            .filter { name in
                !name.hasPrefix(".") && !TuistFolder.skipped.contains(name)
                    && fileManager
                    .fileExists(atPath: base.appendingPathComponent(name).appendingPathComponent("Project.swift").path)
            }
            .map { TuistManifestPaths.path($0, in: tuistDirectory) }
    }
}
