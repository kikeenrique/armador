//
//  SwiftPackageRepositoryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("A repository that is a Swift package")
struct SwiftPackageRepositoryTests {
    @Suite("the project kind")
    struct Kind {
        @Test("a Tuist manifest wins, a root Package.swift alone is a package, neither is no kind",
              arguments: [(true, true, ProjectKind.tuistApp), (true, false, .tuistApp), (false, true, .swiftPackage)])
        func decide(tuist: Bool, package: Bool, kind: ProjectKind) {
            // Given/When/Then: the decision follows what is on disk.
            #expect(ProjectKind.decide(tuistManifestFound: tuist, rootPackageManifest: package) == kind)
        }

        @Test("neither manifest is no kind")
        func neither() {
            // Given/When/Then: nothing to decide from.
            #expect(ProjectKind.decide(tuistManifestFound: false, rootPackageManifest: false) == nil)
        }

        @Test("on disk: Tuist's own Tuist/Package.swift makes no package; a root Package.swift does")
        func detect() throws {
            // Given: an app with `Tuist/Package.swift`, and a package with a root `Package.swift`.
            let tests = SwiftPackageRepositoryTests()
            let app = try tests.repository(["Project.swift": "let project", "Tuist/Package.swift": "let package"])
            let package = try tests.repository(["Package.swift": "let package", "Sources/Tool/main.swift": ""])
            let both = try tests.repository(["Apps/Project.swift": "let project", "Package.swift": "let package"])
            defer { [app, package, both].forEach { try? FileManager.default.removeItem(at: $0) } }

            // When/Then: the app is an app, the package a package, and Tuist wins when both exist.
            #expect(ProjectKind.detect(root: app) == .tuistApp)
            #expect(ProjectKind.detect(root: package) == .swiftPackage)
            #expect(ProjectKind.detect(root: both) == .tuistApp)
        }
    }

    @Suite("the gathered package")
    struct Gathered {
        @Test("dump-package's JSON decodes, extra keys ignored")
        func decode() throws {
            // Given: an excerpt in the shape `swift package dump-package` prints.
            let json = """
            {"name": "Tool", "toolsVersion": {"_version": "6.0.0"},
             "products": [{"name": "tool", "targets": ["Tool"], "type": {"executable": null}}],
             "targets": [{"name": "Tool", "type": "executable", "dependencies": []},
                         {"name": "ToolSupport", "type": "regular", "path": "Support",
                          "resources": [{"path": "tasks", "rule": {"copy": {}}}]}]}
            """

            // When: it is decoded.
            let dump = try JSONDecoder().decode(SwiftPackageDump.self, from: Data(json.utf8))

            // Then: the name, the targets with the set path, and the product's name.
            #expect(dump == SwiftPackageDump(
                name: "Tool",
                targets: [
                    .init(name: "Tool", type: "executable"), .init(name: "ToolSupport", type: "regular", path: "Support")
                ],
                products: [.init(name: "tool")]
            ))
        }

        @Test("each target's folder is the one set, else SwiftPM's default")
        func folders() {
            // Given/When: the package gathered from the dump.
            let paths = SwiftPackageRepositoryTests.package.targets.map(\.path)

            // Then: Sources/<name>, the set folder, Tests/<name>.
            #expect(paths == ["Sources/ToolCore", "Sources/Tool", "Support", "Tests/ToolCoreTests"])
            #expect(GatheredPackageTarget(.init(name: "P", type: "plugin")).path == "Plugins/P")
            #expect(GatheredPackageTarget(.init(name: "X", type: "regular", path: "./Lib/X/")).path == "Lib/X")
        }

        @Test("the target holding a file is the one with the longest folder")
        func longestFolderWins() {
            // Given: a target nested inside another's folder.
            let package = GatheredPackage(SwiftPackageDump(name: "N", targets: [
                .init(name: "Outer", type: "regular", path: "Lib"),
                .init(name: "Inner", type: "regular", path: "Lib/Inner")
            ]))

            // When/Then: each file belongs to the deepest folder holding it; a file in none to no target.
            #expect(package.target(containing: "Lib/Inner/A.swift")?.name == "Inner")
            #expect(package.target(containing: "Lib/B.swift")?.name == "Outer")
            #expect(package.target(containing: "LibOther/C.swift") == nil)
        }

        @Test("the code-style defaults are every target's folder, then Package.swift")
        func codeStyleDefaults() {
            // Given/When/Then: the folders in manifest order, the manifest last.
            #expect(SwiftPackageRepositoryTests.package.codeStyleDefaultPaths
                == ["Sources/ToolCore", "Sources/Tool", "Support", "Tests/ToolCoreTests", "Package.swift"])
        }

        @Test("the facts record the kind and the package; the app's name is the package's")
        func facts() throws {
            // Given/When: a package's facts.
            let stamp = GeneratedFactsStamp(contents: [:], miseSide: [])
            let facts = GatheredFacts.gather(armadorVersion: "1.0.0",
                                             package: SwiftPackageRepositoryTests.dump,
                                             tasks: ["test", "build", "test"],
                                             taskFiles: ["mise/tasks/build"],
                                             stamp: stamp)

            // Then: a package with no Tuist fact, the name as default scheme, the tasks sorted once.
            #expect(facts.projectKind == .swiftPackage)
            #expect(facts.package == SwiftPackageRepositoryTests.package)
            #expect(facts.defaultScheme == "Tool" && facts.appContext.name == "Tool")
            #expect(facts.projects.isEmpty && facts.workspaceSchemes.isEmpty && facts.tuistDirectory.isEmpty)
            #expect(facts.tasks == ["build", "test"])

            // And: the document reads back the same.
            let decoded = try ArmadorJSON.decoder().decode(GatheredFacts.self, from: ArmadorJSON.data(facts))
            #expect(decoded == facts)
        }

        @Test("a file gathered from a Tuist app, with no kind, reads as a Tuist app")
        func tuistFileWithoutKind() throws {
            // Given: a Tuist app's facts, encoded without the new fields.
            let facts = GatheredFacts(armadorVersion: "1.0.0",
                                      stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                                      tuistDirectory: "",
                                      workspaceName: nil,
                                      workspaceSchemes: [],
                                      projects: [],
                                      organizationName: nil,
                                      fileHeaderTemplate: nil,
                                      fileHeaderTemplateFile: nil,
                                      compatibleXcodeVersions: nil,
                                      defaultScheme: "Example",
                                      tasks: [],
                                      taskFiles: [])
            let text = try #require(String(data: ArmadorJSON.data(facts), encoding: .utf8))

            // When: it is decoded.
            let decoded = try ArmadorJSON.decoder().decode(GatheredFacts.self, from: Data(text.utf8))

            // Then: no kind key was written, and the file is a Tuist app's.
            #expect(!text.contains("\"kind\"") && !text.contains("\"package\""))
            #expect(decoded.projectKind == .tuistApp && decoded.package == nil)
        }
    }

    @Suite("the stamp of a package")
    struct Stamp {
        @Test("the inputs are Package.swift, Package.resolved, mise.toml and the task files; the manifest side stops")
        func freshness() throws {
            // Given: a package with its inputs, gathered.
            let tests = SwiftPackageRepositoryTests()
            let root = try tests.repository([
                "Package.swift": "let package",
                "Package.resolved": "{}",
                "mise.toml": "[env]",
                "mise/tasks/build": "#!/bin/sh",
                "Sources/Tool/main.swift": ""
            ])
            defer { try? FileManager.default.removeItem(at: root) }
            let taskFiles = ["mise/tasks/build"]
            let inputs = GeneratedFactsStamp.packageInputPaths(root: root, taskFiles: taskFiles)
            let facts = GatheredFacts.gather(armadorVersion: "1.0.0",
                                             package: SwiftPackageRepositoryTests.dump,
                                             tasks: ["build"],
                                             taskFiles: taskFiles,
                                             stamp: GeneratedFactsStamp(
                                                 contents: GeneratedFactsStamp.contents(of: inputs, root: root),
                                                 miseSide: GeneratedFactsStamp.miseSide(taskFiles: taskFiles)
                                             ))
            #expect(inputs == ["Package.resolved", "Package.swift", "mise.toml", "mise/tasks/build"])
            #expect(GeneratedFactsStore.freshness(facts, root: root) == .current)

            // When: a task script's text changes. Then: nothing, since its task is named by its path.
            try Data("#!/bin/bash".utf8).write(to: root.appendingPathComponent("mise/tasks/build"))
            #expect(GeneratedFactsStore.freshness(facts, root: root) == .current)

            // When: mise.toml changes. Then: a note only.
            try Data("[env]\nA = 1".utf8).write(to: root.appendingPathComponent("mise.toml"))
            #expect(GeneratedFactsStore.freshness(facts, root: root) == .miseChanged)

            // When: the manifest changes. Then: the file is stale.
            try Data("let package = 1".utf8).write(to: root.appendingPathComponent("Package.swift"))
            #expect(GeneratedFactsStore.freshness(facts, root: root) == .stale)
        }
    }

    /// A package shaped like a CLI: two libraries, an executable, a target with its own folder, tests.
    static let dump = SwiftPackageDump(
        name: "Tool",
        targets: [
            .init(name: "ToolCore", type: "regular"),
            .init(name: "Tool", type: "executable"),
            .init(name: "ToolSupport", type: "regular", path: "Support"),
            .init(name: "ToolCoreTests", type: "test")
        ],
        products: [.init(name: "tool")]
    )

    static let package = GatheredPackage(dump)

    /// A fresh folder under the temporary directory holding `files` (path → text).
    private func repository(_ files: [String: String]) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-package-\(UUID().uuidString)")
        for (path, text) in files {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        return root
    }
}
