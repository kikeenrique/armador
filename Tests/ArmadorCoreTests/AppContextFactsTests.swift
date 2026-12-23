//
//  AppContextFactsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("AppContext from the gathered facts")
struct AppContextFactsTests {
    private func facts(sourceFolders: [[String]] = [["Projects/Kit/Sources"], ["Projects/App/Sources"]],
                       extraProjectSchemes: [GatheredScheme] = []) -> GatheredFacts {
        let targets = [
            GatheredTarget(name: "ExampleApp",
                           product: "app",
                           bundleId: "com.example.app",
                           destinations: ["iPhone", "mac"],
                           sourceFolders: sourceFolders[1]),
            GatheredTarget(name: "ExampleKit",
                           product: "framework",
                           destinations: ["iPhone", "appleVision"],
                           sourceFolders: sourceFolders[0]),
            GatheredTarget(name: "ExampleWatch",
                           product: "app",
                           bundleId: "com.example.watch",
                           destinations: ["appleWatch"])
        ]
        let schemes = [
            GatheredScheme(name: "Example", buildTargets: ["ExampleApp"]),
            GatheredScheme(name: "ExampleKit", buildTargets: ["ExampleKit"]),
            GatheredScheme(name: "ExampleWatch", buildTargets: ["ExampleWatch"])
        ]
        let workspace = GatheredScheme(name: "Example-Workspace", buildTargets: targets.map(\.name))
        let project = GatheredProject(name: "Example",
                                      path: "",
                                      organizationName: "Example Ltd",
                                      targets: targets,
                                      schemes: schemes + extraProjectSchemes)
        return GatheredFacts(armadorVersion: "1.0.0",
                             stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                             tuistDirectory: "",
                             workspaceName: nil,
                             workspaceSchemes: [workspace],
                             projects: [project],
                             organizationName: "Example Ltd",
                             fileHeaderTemplate: nil,
                             fileHeaderTemplateFile: nil,
                             compatibleXcodeVersions: nil,
                             defaultScheme: "Example",
                             tasks: ["build", "release-upload-check"],
                             taskFiles: [])
    }

    @Test("The context carries the default scheme, its app module, each scheme's platforms and app id")
    func context() {
        // Given: facts with the app's scheme, two target schemes and the workspace scheme.
        // When: the context is made.
        let context = facts().appContext

        // Then: the values every command's defaults come from.
        #expect(context.name == "Example")
        #expect(context.appModule == "ExampleApp")
        #expect(context.platforms == [.iOS, .macOS])
        #expect(context.platforms(ofScheme: "ExampleKit") == [.iOS, .visionOS])
        #expect(context.platforms(ofScheme: "ExampleWatch") == [.watchOS])
        #expect(context.platforms(ofScheme: "Example-Workspace") == [.iOS, .macOS, .visionOS, .watchOS])
        #expect(context.schemeBundleIdentifiers["Example"] == "com.example.app")
        #expect(context.schemeBundleIdentifiers["ExampleKit"] == nil)
        #expect(context.organizationName == "Example Ltd")
        #expect(context.definesTask("release-upload-check") && !context.definesTask("release-archive-audit"))
    }

    @Test("The full docs build names a scheme the workspace alone holds without a suffix")
    func docsSchemeInTheWorkspaceAlone() {
        // Given: facts whose workspace holds `Example-Workspace` and whose project does not.
        let context = facts().appContext

        // When: the full docs build names its scheme.
        let scheme = DocsBuildInvocation.workspaceScheme(in: context)

        // Then: the bare name; the context lists the project's schemes without the workspace's.
        #expect(scheme == "Example-Workspace")
        #expect(context.projectSchemes == ["Example", "ExampleKit", "ExampleWatch"])
    }

    @Test("The full docs build names a scheme a project holds too with the workspace's suffix")
    func docsSchemeInAProjectToo() {
        // Given: facts whose workspace and project each hold `Example-Workspace`.
        let context = facts(extraProjectSchemes: [GatheredScheme(name: "Example-Workspace")]).appContext

        // When: the full docs build names its scheme.
        let scheme = DocsBuildInvocation.workspaceScheme(in: context)

        // Then: the suffix says which container's scheme is meant.
        #expect(scheme == "Example-Workspace (Example Workspace)")
    }

    @Test("The modules folder is the common parent of the module folders", arguments: [
        ([["Projects/Kit/Sources"], ["Projects/App/Sources"]], "Projects"),
        ([["Sources/Modules/Kit/Sources"], ["Sources/Modules/App/Tests"]], "Sources/Modules"),
        ([["Apps/Kit/Sources"], ["Apps/Shared/Sources"]], "Apps"),
        ([["Sources"], ["App/Sources"]], "Projects"),
        ([["Projects/Kit/Sources"], ["Other/App/Sources"]], "Projects"),
        ([["Apps/App/UITests/Shared", "Package/Sources/app-cli"], ["Apps/App/Sources", "Apps/Shared/Sources"]], "Apps")
    ])
    func modulesDirectory(folders: [[String]], expected: String) {
        // Given: targets whose sources sit in `folders`. When: the folder is derived.
        // Then: the common parent, or the default when the folders share none or name no module; a Swift
        // package's `Package/Sources/<target>` names no module.
        #expect(facts(sourceFolders: folders).modulesDirectory == expected)
    }

    @Test("The Tuist folder is the root, else the one folder one level down holding a manifest")
    func tuistFolder() throws {
        // Given: a repository whose manifests sit in `Apps`, with build output and Tuist's folder beside it.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tuist-folder-\(UUID().uuidString)")
        for folder in ["Apps", "build", "Tuist", ".hidden", "Docs"] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(folder),
                                                    withIntermediateDirectories: true)
        }
        for file in ["Apps/Workspace.swift", "build/Project.swift", "Tuist/Project.swift", ".hidden/Project.swift"] {
            try Data().write(to: root.appendingPathComponent(file))
        }

        // When / Then: the one folder is found; a second one makes it ambiguous; a root manifest wins.
        #expect(try TuistFolder.locate(root: root) == "Apps")
        try Data().write(to: root.appendingPathComponent("Docs/Project.swift"))
        #expect(throws: TuistFolderError.several(["Apps", "Docs"])) { try TuistFolder.locate(root: root) }
        try Data().write(to: root.appendingPathComponent("Project.swift"))
        #expect(try TuistFolder.locate(root: root).isEmpty)
        #expect(TuistFolderError.several(["Apps", "Docs"]).message.contains("--workspace-dir"))
    }

    @Test("No manifest anywhere is an error saying where armador looked")
    func noTuistFolder() throws {
        // Given: an empty repository. When / Then: the error.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tuist-none-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        #expect(throws: TuistFolderError.none) { try TuistFolder.locate(root: root) }
    }
}
