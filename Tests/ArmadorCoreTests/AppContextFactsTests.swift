//
//  AppContextFactsTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("AppContext from the gathered facts")
struct AppContextFactsTests {
    private func facts(sourceFolders: [[String]] = [["Projects/Kit/Sources"], ["Projects/App/Sources"]])
        -> GatheredFacts {
        let targets = [
            GatheredTarget(name: "ExampleApp", product: "app", bundleId: "com.example.app",
                           destinations: ["iPhone", "mac"], sourceFolders: sourceFolders[1]),
            GatheredTarget(name: "ExampleKit", product: "framework", destinations: ["iPhone", "appleVision"],
                           sourceFolders: sourceFolders[0]),
            GatheredTarget(name: "ExampleWatch", product: "app", bundleId: "com.example.watch",
                           destinations: ["appleWatch"])
        ]
        let project = GatheredProject(name: "Example", path: "", organizationName: "Example Ltd", targets: targets,
                                      schemes: [GatheredScheme(name: "Example", buildTargets: ["ExampleApp"])])
        return GatheredFacts(armadorVersion: "1.0.0", stamp: GeneratedFactsStamp(contents: [:]), tuistDirectory: "",
                             workspaceName: nil, workspaceSchemes: [], projects: [project],
                             organizationName: "Example Ltd", fileHeaderTemplate: nil, fileHeaderTemplateFile: nil,
                             compatibleXcodeVersions: nil, defaultScheme: "Example",
                             tasks: ["build", "release-upload-check"], taskFiles: [])
    }

    @Test("The context carries the default scheme, its app module, each scheme's platforms and app id")
    func context() {
        // Given: facts with a declared app scheme and two generated ones.
        // When: the context is made.
        let context = facts().appContext

        // Then: the values every command's defaults come from.
        #expect(context.name == "Example")
        #expect(context.appModule == "ExampleApp")
        #expect(context.platforms == [.iOS, .macOS])
        #expect(context.platforms(ofScheme: "ExampleKit") == [.iOS, .visionOS])
        #expect(context.platforms(ofScheme: "ExampleWatch") == [])
        #expect(context.platforms(ofScheme: "Example-Workspace") == [.iOS, .macOS, .visionOS])
        #expect(context.schemeBundleIdentifiers["Example"] == "com.example.app")
        #expect(context.schemeBundleIdentifiers["ExampleKit"] == nil)
        #expect(context.organizationName == "Example Ltd")
        #expect(context.definesTask("release-upload-check") && !context.definesTask("release-archive-audit"))
    }

    @Test("The modules folder is the common parent of the module folders", arguments: [
        ([["Projects/Kit/Sources"], ["Projects/App/Sources"]], "Projects"),
        ([["Sources/Modules/Kit/Sources"], ["Sources/Modules/App/Tests"]], "Sources/Modules"),
        ([["Apps/Kit/Sources"], ["Apps/Shared/Sources"]], "Apps"),
        ([["Sources"], ["App/Sources"]], "Projects"),
        ([["Projects/Kit/Sources"], ["Other/App/Sources"]], "Projects")
    ])
    func modulesDirectory(folders: [[String]], expected: String) {
        // Given: targets whose sources sit in `folders`. When: the folder is derived.
        // Then: the common parent, or the default when the folders share none or name no module.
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

    @Test("developer-config lists every setting with its source and never prints a secret")
    func developerConfigReport() throws {
        // Given: a team in the environment, a key in the file, and the app's organisation.
        let file = "[app_store_connect]\nkey_id = \"FILEKEY001\"\nissuer_id = \"issuer\"\n[copyright]\nnotice = \"N.\"\n"

        // When: the lines are made.
        let lines = try DeveloperConfigReport.lines(environment: ["DEVELOPMENT_TEAM": "ENVTEAM001"], fileText: file,
                                                    organizationName: "Example Ltd")

        // Then: sources named, secrets shown only as set, unset settings said so.
        #expect(lines.contains("team: set (environment)"))
        #expect(lines.contains("app_store_connect.key_id: set (file)"))
        #expect(lines.contains("app_store_connect.key_path: unset"))
        #expect(lines.contains("copyright.owner: Example Ltd (the app's organizationName)"))
        #expect(lines.contains("copyright.notice: N. (file)"))
        #expect(!lines.joined().contains("ENVTEAM001") && !lines.joined().contains("FILEKEY001"))
    }

    @Test("The template --init writes holds every key, empty, and is accepted")
    func template() throws {
        // Given / When: the template read back.
        let file = try DeveloperConfig.validated(DeveloperConfigReport.template)

        // Then: every key armador reads is there with an empty value.
        let keys = Set(file.entries.map { "\($0.table).\($0.key)" })
        let expected = Set(DeveloperConfig.keys.flatMap { table, names in names.map { "\(table).\($0)" } })
        #expect(keys == expected)
        let values = file.entries.map(\.value)
        #expect(values == Array(repeating: "", count: values.count))
    }
}
