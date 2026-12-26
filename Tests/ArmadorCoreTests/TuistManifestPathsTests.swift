//
//  TuistManifestPathsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TuistManifestPaths")
struct TuistManifestPathsTests {
    /// Facts whose manifests sit in `tuistDirectory`, with one project in each of `projectPaths`.
    private func facts(tuistDirectory: String, projectPaths: [String]) -> GatheredFacts {
        GatheredFacts(armadorVersion: "1.0.0",
                      stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                      tuistDirectory: tuistDirectory,
                      workspaceName: projectPaths.count > 1 ? "Example" : nil,
                      workspaceSchemes: [],
                      projects: projectPaths.map { GatheredProject(name: "Example", path: $0) },
                      organizationName: nil,
                      fileHeaderTemplate: nil,
                      fileHeaderTemplateFile: nil,
                      compatibleXcodeVersions: nil,
                      defaultScheme: "Example",
                      tasks: [],
                      taskFiles: [])
    }

    @Test("With everything at the root, every path is the root-relative name read before")
    func rootLayout() {
        // Given: facts with one project at the root and a root `Tuist/` folder.
        let paths = TuistManifestPaths(facts: facts(tuistDirectory: "", projectPaths: [""]), tuistFolder: "Tuist")

        // When/Then: the same paths as the root layout, and the defaults the commands always used.
        #expect(paths == .rootLayout)
        #expect(paths.helpersFolder == "Tuist/ProjectDescriptionHelpers")
        #expect(paths.helpersFolder == TestTreeFiles.helpersFolder)
        #expect(paths.configManifest == "Tuist.swift")
        #expect(paths.testPlan("Logic") == "Logic.xctestplan")
        #expect(paths.schemeManifestCandidates == ["Project.swift", "Tuist.swift"])
        #expect(paths.codeStyleDefaultPaths(modulesDirectory: "Projects")
            == ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts", "tools"])
    }

    @Test("Manifests one level down with Tuist/ at the root are read where they sit")
    func oneLevelDown() {
        // Given: the project in `Apps/Example`, the workspace in `Apps`, and `Tuist/` at the root.
        let paths = TuistManifestPaths(facts: facts(tuistDirectory: "Apps", projectPaths: ["Apps/Example"]),
                                       tuistFolder: "Tuist")

        // When/Then: the helpers and `Tuist.swift` beside the root `Tuist/`, the plans and project in `Apps`.
        #expect(paths.helpersFolder == "Tuist/ProjectDescriptionHelpers")
        #expect(paths.configManifest == "Tuist.swift")
        #expect(paths.testPlan("Logic") == "Apps/Logic.xctestplan")
        #expect(paths.schemeManifestCandidates
            == ["Apps/Project.swift", "Apps/Example/Project.swift", "Apps/Tuist.swift", "Tuist.swift"])
        #expect(paths.codeStyleDefaultPaths(modulesDirectory: "Projects")
            == ["Projects", "Tuist", "Apps/Example/Project.swift", "Tuist.swift", "scripts", "tools"])
    }

    @Test("A workspace of two projects reads both manifests; one inside the modules folder comes with it")
    func workspaceOfTwoProjects() {
        // Given: a workspace in `Apps` listing a project there and one inside the modules folder.
        let paths = TuistManifestPaths(facts: facts(tuistDirectory: "Apps", projectPaths: ["Apps/Example", "Apps/Kit"]),
                                       tuistFolder: "Tuist")

        // When: the code-style defaults with the modules folder outside, then holding one project.
        let outside = paths.codeStyleDefaultPaths(modulesDirectory: "Projects")
        let inside = paths.codeStyleDefaultPaths(modulesDirectory: "Apps/Kit")

        // Then: both manifests are read for the scheme check; the style defaults add the workspace and
        // skip the one already read.
        #expect(paths.projectManifests == ["Apps/Example/Project.swift", "Apps/Kit/Project.swift"])
        #expect(paths.workspaceManifest == "Apps/Workspace.swift")
        #expect(paths.schemeManifestCandidates == [
            "Apps/Project.swift",
            "Apps/Example/Project.swift",
            "Apps/Kit/Project.swift",
            "Apps/Tuist.swift",
            "Tuist.swift"
        ])
        #expect(outside == [
            "Projects",
            "Tuist",
            "Apps/Workspace.swift",
            "Apps/Example/Project.swift",
            "Apps/Kit/Project.swift",
            "Tuist.swift",
            "scripts",
            "tools"
        ])
        #expect(inside == [
            "Apps/Kit",
            "Tuist",
            "Apps/Workspace.swift",
            "Apps/Example/Project.swift",
            "Tuist.swift",
            "scripts",
            "tools"
        ])
    }

    @Test("The manifests are the Tuist folder's contents and the manifest names in the located folders")
    func isManifest() {
        // Given: the root layout, and a workspace in `Apps` of two projects with `Tuist/` at the root.
        let root = TuistManifestPaths.rootLayout
        let workspace = facts(tuistDirectory: "Apps", projectPaths: ["Apps/Example", "Apps/Kit"])
        let located = TuistManifestPaths(facts: workspace, tuistFolder: "Tuist")

        // When/Then: the root names and `Tuist/` at the root; each located manifest one level down.
        #expect([
            "Project.swift",
            "Tuist.swift",
            "Workspace.swift",
            "Package.swift",
            "Tuist/Package.swift",
            "Tuist/ProjectDescriptionHelpers/Module.swift"
        ].allSatisfy(root.isManifest))
        #expect(!root.isManifest("Apps/Project.swift"))
        #expect(!root.isManifest("Projects/Kit/Sources/Project.swift"))
        #expect([
            "Apps/Workspace.swift",
            "Apps/Example/Project.swift",
            "Apps/Kit/Project.swift",
            "Apps/Kit/Package.swift",
            "Tuist.swift",
            "Tuist/ProjectDescriptionHelpers/Module.swift"
        ]
        .allSatisfy(located.isManifest))
        #expect(!located.isManifest("Apps/Example/Sources/App.swift"))
        #expect(!located.isManifest("Apps/Example/Workspace/Project.swift"))
    }

    @Test("Without a Tuist/ folder, it is named where it would sit in the Tuist folder")
    func noTuistFolder() {
        // Given: manifests in `Apps` and no `Tuist/` folder anywhere.
        let paths = TuistManifestPaths(tuistDirectory: "Apps", tuistFolder: nil)

        // When/Then: the folder, its helpers and `Tuist.swift` all inside `Apps`; the project is `Apps`'s own.
        #expect(paths.tuistFolderPath == "Apps/Tuist")
        #expect(paths.helpersFolder == "Apps/Tuist/ProjectDescriptionHelpers")
        #expect(paths.configManifest == "Apps/Tuist.swift")
        #expect(paths.projectManifests == ["Apps/Project.swift"])
    }

    @Test("The code-style commands take the located defaults, and SwiftFormat excludes that Tuist/ folder")
    func codeStyleUsesLocatedDefaults() throws {
        // Given: manifests one level down with `Tuist/` beside them in `Apps`.
        let manifests = TuistManifestPaths(tuistDirectory: "Apps",
                                           tuistFolder: "Apps/Tuist",
                                           projectDirectories: ["Apps"])
        let defaults = CodeStyleFixInvocation.defaultPaths(modulesDirectory: "Projects", manifests: manifests)

        // When: no path is given to either command, then one is.
        let fix = CodeStyleFixInvocation.paths([], defaults: defaults)
        let headers = try CodeStyleHeaders.parse(["--check"], defaults: defaults)
        let given = try CodeStyleHeaders.parse(["--fix", "Apps"], defaults: defaults)
        let arguments = CodeStyleFixInvocation.swiftFormatArguments(paths: ["A"],
                                                                    tuistFolder: manifests.tuistFolderPath,
                                                                    appConfigurationExists: false)

        // Then: the located defaults, an explicit path still wins, and the exclusion follows the folder.
        #expect(defaults == ["Projects", "Apps/Tuist", "Apps/Project.swift", "Apps/Tuist.swift", "scripts", "tools"])
        #expect(fix == defaults)
        #expect(headers.paths == defaults)
        #expect(given.paths == ["Apps"])
        #expect(arguments == [
            "--config",
            ".armador/swift-format",
            "A",
            "--exclude",
            "Apps/Tuist/.build,**/Derived,tmp",
            "--cache",
            "ignore"
        ])
    }
}
