//
//  GatheredFactsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("GatheredFacts")
struct GatheredFactsTests {
    private let stamp = GeneratedFactsStamp(contents: ["Project.swift": Data("let project".utf8)], miseSide: [])

    private func project() throws -> TuistProjectDump {
        try JSONDecoder().decode(TuistProjectDump.self, from: Data(TuistDumpDecodingTests.projectJSON.utf8))
    }

    private func facts(workspace: TuistWorkspaceDump? = nil,
                       projects: [(path: String, dump: TuistProjectDump)]) -> GatheredFacts {
        let tuist = GatheredTuistInputs(
            tuistDirectory: "",
            workspace: workspace,
            config: TuistConfigDump(compatibleXcodeVersions: "exact 26.0"),
            projects: projects,
            workspaceSchemes: SchemeFileFixtures.workspaceSchemes(named: workspace?.name ?? "Example"),
            projectSchemes: Dictionary(uniqueKeysWithValues: projects.map {
                ($0.path, SchemeFileFixtures.projectSchemes)
            })
        )
        return GatheredFacts.gather(armadorVersion: "1.0.0",
                                    tuist: tuist,
                                    tasks: ["test", "build", "test"],
                                    taskFiles: ["mise.toml"],
                                    stamp: stamp)
    }

    @Test("Without a Workspace.swift the default scheme is the project's name")
    func defaultSchemeIsTheProjectName() throws {
        // Given: one project at the root and no workspace.
        // When: its facts are gathered.
        let facts = try facts(projects: [("", project())])

        // Then: the project names the default scheme, and the app-wide facts are copied.
        #expect(facts.defaultScheme == "Example")
        #expect(facts.workspaceName == nil)
        #expect(facts.organizationName == "Example Ltd")
        #expect(facts.compatibleXcodeVersions == "exact 26.0")
        #expect(facts.tasks == ["build", "test"])
        #expect(facts.definesTask("build") && !facts.definesTask("release"))
    }

    @Test("With a Workspace.swift the default scheme is the workspace's name")
    func defaultSchemeIsTheWorkspaceName() throws {
        // Given: a workspace named differently from its project.
        let workspace = TuistWorkspaceDump(name: "ExampleSuite")

        // When: the facts are gathered.
        let facts = try facts(workspace: workspace, projects: [("Example", project())])

        // Then: the workspace names it.
        #expect(facts.defaultScheme == "ExampleSuite")
        #expect(facts.projects.map(\.path) == ["Example"])
    }

    @Test("An app target's generated scheme builds and archives the app and tests nothing")
    func appScheme() throws {
        // Given: the project with the schemes Tuist generated for it.
        let facts = try facts(projects: [("", project())])

        // When: the app target's scheme is resolved.
        let scheme = try #require(facts.scheme(named: "ExampleApp"))

        // Then: targets, platforms, bundle id and deployment targets follow the app; no test is inferred.
        #expect(scheme.targets == ["ExampleApp"])
        #expect(scheme.platforms == [.iOS, .macOS])
        #expect(scheme.unsupportedDestinations.isEmpty)
        #expect(scheme.appTarget == "ExampleApp")
        #expect(scheme.bundleIdentifier == "com.example.app")
        #expect(scheme.deploymentTargets == ["iOS": "26.0", "macOS": "26.0"])
        #expect(scheme.testTargets.isEmpty)
        #expect(scheme.archives)
    }

    @Test("The scheme named after no target holds the tests Tuist grouped by name; it archives no app")
    func groupScheme() throws {
        // Given: the project, whose default scheme `Example` is the one grouping the tests.
        let facts = try facts(projects: [("", project())])

        // When: the default scheme is resolved.
        let scheme = try #require(facts.defaultSchemeFacts)

        // Then: tests by kind and the plan come from the file; no app, so nothing archives.
        #expect(scheme.name == "Example")
        #expect(scheme.testTargets == [
            .unit: ["ExampleKitTests"],
            .snapshot: ["ExampleKitSnapshotTests"],
            .ui: ["ExampleUITests"]
        ])
        #expect(scheme.testPlans == ["Plans/Unit.xctestplan"])
        #expect(scheme.appTarget == nil && !scheme.archives)
    }

    @Test("A framework's generated scheme builds it and tests nothing, even with test targets depending on it")
    func frameworkScheme() throws {
        // Given: the project; `ExampleKitTests` depends on `ExampleKit` in the manifest.
        let facts = try facts(projects: [("", project())])

        // When: the framework's scheme is resolved.
        let scheme = try #require(facts.scheme(named: "ExampleKit"))

        // Then: it builds that target only; no app, no id, no test.
        #expect(scheme.targets == ["ExampleKit"])
        #expect(scheme.platforms == [.iOS, .visionOS])
        #expect(scheme.bundleIdentifier == nil)
        #expect(scheme.testTargets.isEmpty)
    }

    @Test("The workspace scheme builds every target and tests every test target")
    func workspaceScheme() throws {
        // Given: a workspace whose generated scheme spans the project.
        let facts = try facts(workspace: TuistWorkspaceDump(name: "ExampleSuite"), projects: [("", project())])

        // When: `<name>-Workspace` is resolved.
        let scheme = try #require(facts.scheme(named: "ExampleSuite-Workspace"))

        // Then: every platform, the first app, the tests by kind.
        #expect(scheme.platforms == [.iOS, .macOS, .visionOS, .watchOS])
        #expect(scheme.appTarget == "ExampleApp")
        #expect(scheme.testTargets[.ui] == ["ExampleUITests"])
        #expect(facts.schemeNames.first == "Example")
    }

    @Test("A watch app's scheme builds for watchOS, with no unsupported destination left")
    func watchDestination() throws {
        // Given: the project's watch app.
        let facts = try facts(projects: [("", project())])

        // When: its generated scheme is resolved.
        let scheme = try #require(facts.scheme(named: "ExampleWatch"))
        let target = try #require(facts.target(named: "ExampleWatch"))

        // Then: the watchOS platform, and nothing kept as unsupported.
        #expect(scheme.platforms == [.watchOS])
        #expect(scheme.unsupportedDestinations.isEmpty)
        #expect(target.unsupportedDestinations.isEmpty && target.platforms == ["watchos"])
        #expect(scheme.bundleIdentifier == "com.example.watch")
    }

    @Test("An unknown scheme has no facts; a target with no scheme file has no scheme; every file is listed")
    func unknownScheme() throws {
        // Given: the project. When: an unknown name and a test target's name are asked for.
        let facts = try facts(projects: [("", project())])

        // Then: nil for both, and the names are the files' with the workspace's.
        #expect(facts.scheme(named: "Missing") == nil)
        #expect(facts.scheme(named: "ExampleKitTests") == nil)
        #expect(facts.schemeNames == ["Example", "Example-Workspace", "ExampleApp", "ExampleKit", "ExampleWatch"])
    }

    @Test("Tuist destination names map onto armador's platforms")
    func destinations() {
        // Given / When / Then: each known name, and the ones armador does not build for.
        #expect(TuistDestination.platforms(of: ["mac", "iPad", "iPhone", "appleVision"]) == [.iOS, .macOS, .visionOS])
        #expect(TuistDestination.platforms(of: ["appleWatch", "iPhone"]) == [.iOS, .watchOS])
        #expect(TuistDestination.platforms(of: ["appleTv", "iPhone"]) == [.iOS, .tvOS])
        #expect(TuistDestination.unsupported(["macCatalyst", "iPhone", "appleWatch", "appleTv", "macCatalyst"])
            == ["macCatalyst"])
    }

    @Test("The generated file holds no secret from the manifests' settings")
    func noSettingsCopied() throws {
        // Given: a project whose settings carry a team value.
        let facts = try facts(projects: [("", project())])

        // When: the facts are encoded as the file is written.
        let text = try #require(String(data: ArmadorJSON.data(facts), encoding: .utf8))

        // Then: the value is not in it, and the version and stamp are.
        #expect(!text.contains("SECRET"))
        #expect(text.contains("\"armadorVersion\" : \"1.0.0\""))
        #expect(text.contains(stamp.tuistDigest))
    }
}
