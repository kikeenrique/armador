//
//  TuistDumpDecodingTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("tuist dump decoding")
struct TuistDumpDecodingTests {
    /// A project in the shape `tuist dump project` prints, with keys armador does not read left in.
    static let projectJSON = """
    {
      "additionalFiles": [],
      "name": "Example",
      "organizationName": "Example Ltd",
      "fileHeaderTemplate": {"string": {"_0": "Header for __FILENAME__"}},
      "options": {"automaticSchemesOptions": {"enabled": {"codeCoverageEnabled": false}}},
      "schemes": [
        {
          "buildAction": {"findImplicitDependencies": true, "targets": [{"targetName": "ExampleApp"}]},
          "hidden": false,
          "name": "Example",
          "shared": true,
          "testAction": {
            "attachDebugger": true,
            "targets": [
              {"isSkipped": false, "target": {"targetName": "ExampleKitTests"}},
              {"isSkipped": false, "target": {"targetName": "ExampleKitSnapshotTests"}},
              {"isSkipped": false, "target": {"targetName": "ExampleUITests"}}
            ]
          },
          "archiveAction": {"configuration": {"rawValue": "Release"}}
        },
        {
          "buildAction": {"targets": []},
          "name": "Example-Tests",
          "testAction": {
            "targets": [],
            "testPlans": [{"path": {"_0": {"pathString": "Unit.xctestplan", "type": "relativeToRoot"}}}]
          }
        }
      ],
      "settings": {"base": {"DEVELOPMENT_TEAM": {"string": {"_0": "SECRET"}}}},
      "targets": [
        {
          "buildableFolders": [],
          "bundleId": "com.example.app",
          "dependencies": [{"target": {"name": "ExampleKit", "status": "required"}}, {"sdk": {"name": "AVKit"}}],
          "deploymentTargets": {"iOS": "26.0", "macOS": "26.0"},
          "destinations": ["iPhone", "iPad", "mac"],
          "name": "ExampleApp",
          "product": "app",
          "sources": {"globs": [{"excluding": [{"pathString": "Sources/Skip/**", "type": "relativeToManifest"}],
                                 "glob": {"pathString": "Sources/**", "type": "relativeToManifest"},
                                 "type": "alwaysPresent"}]}
        },
        {
          "bundleId": "com.example.kit",
          "deploymentTargets": {"iOS": "26.0"},
          "destinations": ["iPhone", "appleVision"],
          "name": "ExampleKit",
          "product": "framework",
          "buildableFolders": [{"path": {"pathString": "Kit/Sources", "type": "relativeToManifest"}, "exceptions": []}]
        },
        {"bundleId": "com.example.kit.tests", "destinations": ["iPhone"], "name": "ExampleKitTests",
         "product": "unit_tests", "dependencies": [{"target": {"name": "ExampleKit"}}]},
        {"bundleId": "com.example.kit.snapshots", "destinations": ["iPhone"], "name": "ExampleKitSnapshotTests",
         "product": "unit_tests", "dependencies": [{"target": {"name": "ExampleKit"}}]},
        {"bundleId": "com.example.ui", "destinations": ["iPhone"], "name": "ExampleUITests",
         "product": "ui_tests", "dependencies": [{"target": {"name": "ExampleApp"}}]},
        {"bundleId": "com.example.watch", "deploymentTargets": {"watchOS": "26.0"}, "destinations": ["appleWatch"],
         "name": "ExampleWatch", "product": "app"}
      ]
    }
    """

    @Test("A project dump reads only the named fields and tolerates every other key")
    func project() throws {
        // Given: a project dump with settings, options and keys armador never reads.
        // When: it is decoded.
        let dump = try JSONDecoder().decode(TuistProjectDump.self, from: Data(Self.projectJSON.utf8))

        // Then: the fields armador needs are there.
        #expect(dump.name == "Example")
        #expect(dump.organizationName == "Example Ltd")
        #expect(dump.fileHeaderTemplate == "Header for __FILENAME__")
        #expect(dump.targets.map(\.name) == ["ExampleApp", "ExampleKit", "ExampleKitTests",
                                             "ExampleKitSnapshotTests", "ExampleUITests", "ExampleWatch"])
        let app = try #require(dump.targets.first)
        #expect(app.bundleId == "com.example.app")
        #expect(app.destinations == ["iPhone", "iPad", "mac"])
        #expect(app.deploymentTargets == ["iOS": "26.0", "macOS": "26.0"])
        #expect(app.targetDependencies == ["ExampleKit"])
        #expect(app.sourceFolders(manifestDirectory: "App", tuistRootDirectory: "") == ["App/Sources"])
        #expect(dump.targets[1].sourceFolders(manifestDirectory: "", tuistRootDirectory: "") == ["Kit/Sources"])
    }

    @Test("A scheme dump reads its build and test targets, test plans and archive action")
    func schemes() throws {
        // Given: the project dump's two declared schemes.
        // When: it is decoded.
        let dump = try JSONDecoder().decode(TuistProjectDump.self, from: Data(Self.projectJSON.utf8))

        // Then: each scheme's actions are read.
        #expect(dump.schemes.first == TuistSchemeDump(name: "Example",
                                                      buildTargets: ["ExampleApp"],
                                                      testTargets: ["ExampleKitTests", "ExampleKitSnapshotTests",
                                                                    "ExampleUITests"],
                                                      archives: true))
        let tests = try #require(dump.schemes.last)
        #expect(tests.testPlans == [TuistPathDump(pathString: "Unit.xctestplan", type: "relativeToRoot")])
        #expect(!tests.archives)
    }

    @Test("A workspace dump reads its name, projects and schemes")
    func workspace() throws {
        // Given: a workspace dump listing two projects.
        let json = """
        {"additionalFiles": [], "generationOptions": {"enableAutomaticXcodeSchemes": false}, "name": "Example",
         "projects": [{"pathString": "Example", "type": "relativeToManifest"},
                      {"pathString": "ExampleKit", "type": "relativeToManifest"}],
         "schemes": []}
        """

        // When: it is decoded and its project folders worked out under `Apps`.
        let dump = try JSONDecoder().decode(TuistWorkspaceDump.self, from: Data(json.utf8))

        // Then: both projects are found, repository-relative.
        #expect(dump.name == "Example")
        #expect(GatheredFacts.projectDirectories(dump, tuistDirectory: "Apps") == ["Apps/Example", "Apps/ExampleKit"])
    }

    @Test("A config dump reads the pinned Xcode versions; `all` pins none", arguments: [
        (#"{"project": {"tuist": {"compatibleXcodeVersions": {"all": {}}}}, "url": "https://tuist.dev"}"#, nil),
        (#"{"project": {"tuist": {"compatibleXcodeVersions": {"exact": {"_0": "26.0"}}}}}"#, "exact 26.0"),
        (#"{"compatibleXcodeVersions": {"list": {"_0": [{"exact": {"_0": "26.0"}}, {"exact": {"_0": "26.1"}}]}}}"#,
         "list exact 26.0, exact 26.1"),
        (#"{"url": "https://tuist.dev"}"#, nil)
    ] as [(String, String?)])
    func config(json: String, expected: String?) throws {
        // Given: a config dump. When: it is decoded.
        let dump = try JSONDecoder().decode(TuistConfigDump.self, from: Data(json.utf8))

        // Then: the pin reads as one line, or nil.
        #expect(dump.compatibleXcodeVersions == expected)
    }

    @Test("mise's task list gives the app's task names and files, global tasks left out")
    func miseTasks() throws {
        // Given: `mise tasks ls --json` with a file task, an inline task and a global one.
        let json = """
        [
          {"name": "build", "aliases": [], "description": "Build", "source": "/repo/mise/tasks/build",
           "file": "/repo/mise/tasks/build", "global": false, "hide": false},
          {"name": "lint", "description": "", "source": "/repo/mise.toml", "file": null, "global": false},
          {"name": "personal", "description": "", "source": "/home/dev/.config/mise/config.toml", "global": true}
        ]
        """

        // When: it is decoded.
        let list = try MiseTaskList(json: Data(json.utf8))

        // Then: the app's tasks only, and their files repository-relative.
        #expect(list.names == ["build", "lint"])
        #expect(list.defines("lint") && !list.defines("personal"))
        #expect(GatheredFacts.repositoryRelative(list.definingFiles, root: "/repo") == ["mise.toml", "mise/tasks/build"])
    }

    @Test("Paths resolve against the manifest's folder or the Tuist root, and never climb above the repository")
    func paths() {
        // Given / When / Then: relative paths in their three forms.
        #expect(TuistPathDump(pathString: "../Shared/Sources", type: "relativeToManifest")
            .repositoryRelative(manifestDirectory: "Apps/Example", tuistRootDirectory: "Apps") == "Apps/Shared/Sources")
        #expect(TuistPathDump(pathString: "Unit.xctestplan", type: "relativeToRoot")
            .repositoryRelative(manifestDirectory: "Apps/Example", tuistRootDirectory: "Apps") == "Apps/Unit.xctestplan")
        #expect(TuistPathDump(pathString: "../../Outside", type: "relativeToManifest")
            .repositoryRelative(manifestDirectory: "Example", tuistRootDirectory: "") == nil)
        // A glob naming single files gives their folder, once.
        let target = TuistTargetDump(name: "ExampleWatch", product: "app",
                                     sourceGlobs: [TuistPathDump(pathString: "Sources/App.swift"),
                                                   TuistPathDump(pathString: "Sources/Intents.swift")])
        #expect(target.sourceFolders(manifestDirectory: "Watch", tuistRootDirectory: "") == ["Watch/Sources"])
    }
}
