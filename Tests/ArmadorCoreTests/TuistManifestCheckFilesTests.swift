//
//  TuistManifestCheckFilesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `manifest-check`: the manifests found in a scratch tree, without facts and without Tuist.
@Suite("manifest-check — the files found in each layout")
struct TuistManifestCheckFilesTests {
    /// A fresh tree holding `files` (repository-relative), each with placeholder content.
    private func tree(_ files: [String]) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("manifest-files-\(UUID().uuidString)")
        for file in files {
            let url = root.appendingPathComponent(file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("// placeholder\n".utf8).write(to: url)
        }
        return root
    }

    @Test("with everything at the root, the files are the ones the check has always read")
    func rootLayout() throws {
        // Given: manifests at the root, the helpers and Package.swift under Tuist/, a module project below.
        let root = try tree([
            "Project.swift",
            "Tuist.swift",
            "Tuist/ProjectDescriptionHelpers/Module.swift",
            "Tuist/Package.swift",
            "Modules/Kit/Project.swift"
        ])
        defer { try? FileManager.default.removeItem(at: root) }

        // When: the files are located.
        let files = TuistManifestCheckFiles.locate(root: root)

        // Then: the root candidates present, in their order, and the Tuist/ paths, as before.
        #expect(files == TuistManifestCheckFiles(helpersDirectory: "Tuist/ProjectDescriptionHelpers",
                                                 rootManifests: ["Project.swift", "Tuist.swift"],
                                                 packageManifestPath: "Tuist/Package.swift"))
    }

    @Test("with the manifests one folder down, the workspace, each project below it and Tuist.swift are found")
    func folderDown() throws {
        // Given: Tuist/ and Tuist.swift at the root, the workspace in Apps/, two projects below it.
        let root = try tree([
            "Tuist.swift",
            "Tuist/ProjectDescriptionHelpers/Module.swift",
            "Tuist/Package.swift",
            "Apps/Workspace.swift",
            "Apps/Example/Project.swift",
            "Apps/Widget/Project.swift",
            "Apps/Notes/README.md"
        ])
        defer { try? FileManager.default.removeItem(at: root) }

        // When: the files are located.
        let files = TuistManifestCheckFiles.locate(root: root)

        // Then: the helpers and Package.swift under the root's Tuist/, every manifest present.
        #expect(files == TuistManifestCheckFiles(
            helpersDirectory: "Tuist/ProjectDescriptionHelpers",
            rootManifests: [
                "Apps/Workspace.swift",
                "Apps/Example/Project.swift",
                "Apps/Widget/Project.swift",
                "Tuist.swift"
            ],
            packageManifestPath: "Tuist/Package.swift"
        ))
    }

    @Test("a repository with no manifest folder is read as the root layout")
    func noManifestFolder() throws {
        // Given: only Tuist.swift at the root.
        let root = try tree(["Tuist.swift"])
        defer { try? FileManager.default.removeItem(at: root) }

        // When: the files are located.
        let files = TuistManifestCheckFiles.locate(root: root)

        // Then: what the root layout finds.
        #expect(files.rootManifests == ["Tuist.swift"])
        #expect(files.helpersDirectory == "Tuist/ProjectDescriptionHelpers")
    }

    @Test("the helpers step is named for the helpers folder the check was given")
    func helpersStepName() {
        // Given: a check whose helpers sit in another folder.
        let check = TuistManifestCheck(projectDescriptionDirectory: "/tuist",
                                       packageDescriptionDirectory: "/pm",
                                       moduleDirectory: "/repo/build/manifest-check",
                                       helpersFolder: "Apps/Tuist/ProjectDescriptionHelpers",
                                       helperFiles: ["Apps/Tuist/ProjectDescriptionHelpers/Module.swift"],
                                       rootManifests: ["Apps/Workspace.swift"],
                                       packageManifest: nil)

        // When/Then: the first step carries that folder's name.
        #expect(check.steps.first?.name == "Apps/Tuist/ProjectDescriptionHelpers")
    }
}
