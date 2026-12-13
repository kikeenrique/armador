//
//  TuistManifestPaths.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Where an app's Tuist manifests sit, repository-relative, as the gathered facts place them: the Tuist
/// folder (``GatheredFacts/tuistDirectory``), the `Tuist/` folder serving it, which may sit above it
/// (``TuistFolder/helpersFolder(root:tuistDirectory:fileManager:)``), and each project's folder. Pure:
/// the located folders come in as values. With everything at the root, every path is the root-relative
/// name armador has always read (``rootLayout``).
public struct TuistManifestPaths: Equatable, Sendable {
    /// The file names Tuist reads as manifests when they sit in a manifest folder (``isManifest(_:)``).
    public static let manifestNames: Set<String> = ["Workspace.swift", "Project.swift", "Tuist.swift", "Package.swift"]

    /// Everything at the repository root, with a `Tuist/` folder there.
    public static let rootLayout = TuistManifestPaths()

    /// The folder holding `Workspace.swift` or `Project.swift`; empty for the root.
    public let tuistDirectory: String
    /// The `Tuist/` folder serving the manifests; nil when there is none.
    public let tuistFolder: String?
    /// Each project's folder, empty for the root: the workspace's projects in its order, or the one at
    /// the Tuist folder.
    public let projectDirectories: [String]
    /// Whether a `Workspace.swift` sits in the Tuist folder.
    public let hasWorkspace: Bool

    /// The `Tuist/` folder, else where it would sit in the Tuist folder, so a missing one is still named.
    public var tuistFolderPath: String {
        tuistFolder ?? Self.path("Tuist", in: tuistDirectory)
    }

    /// The helper sources Tuist builds into `ProjectDescriptionHelpers`.
    public var helpersFolder: String {
        tuistFolderPath + "/ProjectDescriptionHelpers"
    }

    /// `Tuist.swift` where Tuist reads it: beside the `Tuist/` folder, which marks Tuist's root.
    public var configManifest: String {
        let beside = tuistFolderPath.split(separator: "/").dropLast().joined(separator: "/")
        return Self.path("Tuist.swift", in: beside)
    }

    /// The `Workspace.swift` in the Tuist folder, nil when there is none.
    public var workspaceManifest: String? {
        hasWorkspace ? Self.path("Workspace.swift", in: tuistDirectory) : nil
    }

    /// The folders whose ``manifestNames`` are manifests: the Tuist folder, each project's, and the one
    /// holding the `Tuist/` folder (where `Tuist.swift` sits).
    var manifestFolders: Set<String> {
        let beside = tuistFolderPath.split(separator: "/").dropLast().joined(separator: "/")
        return Set([tuistDirectory, beside] + projectDirectories)
    }

    /// Each project's `Project.swift`, in project order.
    public var projectManifests: [String] {
        projectDirectories.map { Self.path("Project.swift", in: $0) }
    }

    /// The manifests that could generate a scheme, to read when present: a `Project.swift` in the Tuist
    /// folder, each project's, and `Tuist.swift` both in the Tuist folder and beside the `Tuist/`
    /// folder. Each once, in that order; the helpers are read as a folder (``helpersFolder``).
    public var schemeManifestCandidates: [String] {
        let all = [Self.path("Project.swift", in: tuistDirectory)] + projectManifests
            + [Self.path("Tuist.swift", in: tuistDirectory), configManifest]
        var seen: Set<String> = []
        return all.filter { seen.insert($0).inserted }
    }

    /// The paths of manifests in `tuistDirectory`, served by `tuistFolder`, for the projects in
    /// `projectDirectories` (the one at `tuistDirectory` when nil or empty), with a `Workspace.swift` there
    /// when `hasWorkspace`.
    public init(tuistDirectory: String = "",
                tuistFolder: String? = "Tuist",
                // swiftlint:disable:next discouraged_optional_collection - public ArmadorCore signature, kept as is
                projectDirectories: [String]? = nil,
                hasWorkspace: Bool = false) {
        self.tuistDirectory = tuistDirectory
        self.tuistFolder = tuistFolder
        let projects = projectDirectories ?? []
        self.projectDirectories = projects.isEmpty ? [tuistDirectory] : projects
        self.hasWorkspace = hasWorkspace
    }

    /// The paths of the gathered `facts`, served by `tuistFolder` (found from `facts.tuistDirectory`).
    public init(facts: GatheredFacts, tuistFolder: String?) {
        self.init(tuistDirectory: facts.tuistDirectory,
                  tuistFolder: tuistFolder,
                  projectDirectories: facts.projects.map(\.path),
                  hasWorkspace: facts.workspaceName != nil)
    }

    /// `name` inside `directory`; `name` alone for the root.
    static func path(_ name: String, in directory: String) -> String {
        directory.isEmpty ? name : directory + "/" + name
    }

    /// Whether the repository-relative `path` is a Tuist manifest: anything under the `Tuist/` folder, or
    /// one of ``manifestNames`` in a manifest folder. With ``rootLayout``, that is `Tuist/…` and those
    /// names at the root.
    public func isManifest(_ path: String) -> Bool {
        if path.hasPrefix(tuistFolderPath + "/") {
            return true
        }
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard let name = parts.last, Self.manifestNames.contains(name) else {
            return false
        }
        return manifestFolders.contains(parts.dropLast().joined(separator: "/"))
    }

    /// The test plan `name` (`<name>.xctestplan`), in the Tuist folder beside the manifests that list it.
    public func testPlan(_ name: String) -> String {
        Self.path(name + ".xctestplan", in: tuistDirectory)
    }

    /// What `code-style-fix` and `code-style-headers` read when no path is given: the modules folder,
    /// the `Tuist/` folder, the `Workspace.swift` when there is one, each project's `Project.swift`, both
    /// outside the modules folder (those inside it are already read with it), `Tuist.swift`, then `scripts`.
    public func codeStyleDefaultPaths(modulesDirectory: String = ModulesLocation.directory) -> [String] {
        let manifests = ([workspaceManifest].compactMap(\.self) + projectManifests).filter {
            ModulesLocation.moduleRelativeComponents($0, modulesDirectory: modulesDirectory) == nil
        }
        let all = [modulesDirectory, tuistFolderPath] + manifests + [configManifest, "scripts"]
        var seen: Set<String> = []
        return all.filter { seen.insert($0).inserted }
    }
}
