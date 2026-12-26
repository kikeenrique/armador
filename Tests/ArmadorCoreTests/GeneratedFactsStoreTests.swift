//
//  GeneratedFactsStoreTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("GeneratedFactsStore")
struct GeneratedFactsStoreTests {
    /// A fresh repository with a project manifest, a helper, `mise.toml` and a task file.
    private func repository() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-facts-\(UUID().uuidString)")
        let helpers = root.appendingPathComponent("Tuist/ProjectDescriptionHelpers")
        try FileManager.default.createDirectory(at: helpers, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("mise/tasks"),
                                                withIntermediateDirectories: true)
        try Data("let project".utf8).write(to: root.appendingPathComponent("Project.swift"))
        try Data("let helper".utf8).write(to: helpers.appendingPathComponent("Module.swift"))
        try Data("[env]".utf8).write(to: root.appendingPathComponent("mise.toml"))
        try Data("#!/bin/sh".utf8).write(to: root.appendingPathComponent("mise/tasks/build"))
        return root
    }

    private func gathered(root: URL, version: String = armadorVersion) -> GatheredFacts {
        let inputs = GeneratedFactsStamp.inputPaths(root: root,
                                                    tuistDirectory: "",
                                                    projectDirectories: [""],
                                                    taskFiles: ["mise/tasks/build"])
        let tuist = GatheredTuistInputs(tuistDirectory: "",
                                        workspace: nil,
                                        config: nil,
                                        projects: [("", TuistProjectDump(name: "Example"))],
                                        workspaceSchemes: [GatheredScheme(name: "Example-Workspace")],
                                        projectSchemes: [:])
        return GatheredFacts.gather(armadorVersion: version,
                                    tuist: tuist,
                                    tasks: ["build"],
                                    taskFiles: ["mise/tasks/build"],
                                    stamp: GeneratedFactsStamp(
                                        contents: GeneratedFactsStamp.contents(of: inputs, root: root),
                                        miseSide: GeneratedFactsStamp.miseSide(taskFiles: ["mise/tasks/build"])
                                    ))
    }

    @Test("The stamp's inputs are the manifests, the helpers, mise.toml and the task files that exist")
    func inputs() throws {
        // Given: the repository. When: its inputs are listed.
        let root = try repository()
        let inputs = GeneratedFactsStamp.inputPaths(root: root,
                                                    tuistDirectory: "",
                                                    projectDirectories: [""],
                                                    taskFiles: ["mise/tasks/build"])

        // Then: every existing input, sorted; the absent Tuist.swift and Workspace.swift are left out.
        #expect(inputs == [
            "Project.swift",
            "Tuist/ProjectDescriptionHelpers/Module.swift",
            "mise.toml",
            "mise/tasks/build"
        ])
    }

    @Test("A Tuist folder above the manifests is found as Tuist finds it, and its files are inputs")
    func tuistFolderAboveTheManifests() throws {
        // Given: manifests in `Apps`, `Tuist/` at the root with helpers, packages and a local package.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-up-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        for folder in ["Apps/Example", "Tuist/ProjectDescriptionHelpers", "Packages/Kit"] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(folder),
                                                    withIntermediateDirectories: true)
        }
        let manifest = """
        let package = Package(name: "Dependencies", dependencies: [
            .package(url: "https://example.com/lib", from: "1.0.0"),
            .package( path: "../Packages/Kit"),
            .package(path: "../Packages/Missing")
        ])
        """
        let files = [
            "Apps/Workspace.swift": "let workspace",
            "Apps/Example/Project.swift": "let project",
            "Tuist/ProjectDescriptionHelpers/Module.swift": "let helper",
            "Tuist/Package.swift": manifest,
            "Tuist/Package.resolved": "{}",
            "Tuist.swift": "let tuist",
            "Packages/Kit/Package.swift": "let kit"
        ]
        for (path, text) in files {
            try Data(text.utf8).write(to: root.appendingPathComponent(path))
        }

        // When: the Tuist folder and the inputs are worked out.
        let found = TuistFolder.helpersFolder(root: root, tuistDirectory: "Apps")
        let inputs = GeneratedFactsStamp.inputPaths(root: root,
                                                    tuistDirectory: "Apps",
                                                    projectDirectories: ["Apps/Example"],
                                                    taskFiles: [])

        // Then: the root `Tuist/` serves `Apps`, and every file of it is an input; the missing package is not.
        #expect(found == "Tuist")
        #expect(inputs == [
            "Apps/Example/Project.swift",
            "Apps/Workspace.swift",
            "Packages/Kit/Package.swift",
            "Tuist.swift",
            "Tuist/Package.resolved",
            "Tuist/Package.swift",
            "Tuist/ProjectDescriptionHelpers/Module.swift"
        ])
        #expect(TuistFolder.helpersFolder(root: root.appendingPathComponent("Apps"), tuistDirectory: "Example") == nil)
    }

    @Test("Only literal local package paths are read from a Package.swift")
    func localPackagePaths() {
        // Given: a manifest with a remote package, two literal paths, an interpolated one and the old form.
        let text = #"""
        .package(url: "https://example.com/a", from: "1.0.0"),
        .package(path: "../Local"),
        .package(
            path: "Vendor/Kit"
        ),
        .package(path: "\(base)/Generated"),
        .package(name: "Old", path: "../Old")
        """#

        // When / Then: the two literal paths, in order.
        #expect(GeneratedFactsStamp.localPackagePaths(packageManifest: text) == ["../Local", "Vendor/Kit"])
    }

    @Test("A stamp is current for the same contents and stale for any other Tuist side")
    func stampMatches() {
        // Given: a stamp of two Tuist-side files.
        let stamp = GeneratedFactsStamp(contents: ["a": Data("1".utf8), "b": Data("2".utf8)], miseSide: [])
        let freshness = { (contents: [String: Data]) in
            stamp.freshness(against: GeneratedFactsStamp(contents: contents, miseSide: []))
        }

        // When / Then: equal contents are current; an edit, a new file or a moved byte are stale.
        #expect(freshness(["b": Data("2".utf8), "a": Data("1".utf8)]) == .current)
        #expect(freshness(["a": Data("1".utf8), "b": Data("3".utf8)]) == .stale)
        #expect(freshness(["a": Data("1".utf8), "b": Data("2".utf8), "c": Data()]) == .stale)
        #expect(freshness(["a": Data("12".utf8), "b": Data()]) == .stale)
    }

    @Test("Only the mise side changed is a note; a Tuist side changed is stale, with or without the mise side",
          arguments: [
              ("let project", "[env]", "#!/bin/sh", GeneratedFactsFreshness.current),
              ("let project", "# a comment\n[env]", "#!/bin/sh", .miseChanged),
              ("let project", "[env]", "#!/bin/zsh", .current),
              ("let edited", "[env]", "#!/bin/sh", .stale),
              ("let edited", "# a comment\n[env]", "#!/bin/zsh", .stale)
          ])
    func sides(project: String, mise: String, task: String, expected: GeneratedFactsFreshness) {
        // Given: a stamp of a manifest, `mise.toml` and a task file, the last two on the mise side.
        let miseSide = GeneratedFactsStamp.miseSide(taskFiles: ["mise/tasks/build"])
        let gathered = ["Project.swift": "let project", "mise.toml": "[env]", "mise/tasks/build": "#!/bin/sh"]
        let stamp = GeneratedFactsStamp(contents: gathered.mapValues { Data($0.utf8) }, miseSide: miseSide)

        // When: the inputs read now are compared with it.
        let current = ["Project.swift": project, "mise.toml": mise, "mise/tasks/build": task]
        let now = GeneratedFactsStamp(contents: current.mapValues { Data($0.utf8) }, miseSide: miseSide)

        // Then: the verdict depends on which side differs.
        #expect(stamp.freshness(against: now) == expected)
    }

    @Test("A written file loads back while its inputs are unchanged")
    func roundTrip() throws {
        // Given: facts gathered from the repository and written.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        let facts = gathered(root: root)
        try store.write(facts)

        // When: they are loaded.
        let loaded = try store.load()

        // Then: they are the same facts, at build/armador.json.
        #expect(loaded == facts)
        #expect(store.file.path.hasSuffix("/build/armador.json"))
    }

    @Test("A missing file says to run mise run generate")
    func missing() throws {
        // Given: a repository never gathered. When: the facts are loaded.
        let store = try GeneratedFactsStore(root: repository())

        // Then: the error is `missing`, and its lines end with the remedy.
        #expect(throws: GeneratedFactsError.missing(path: "build/armador.json")) { try store.load() }
        #expect(GeneratedFactsError.missing(path: "build/armador.json").lines.last?.contains("mise run generate") == true)
    }

    @Test("An edited manifest or helper makes the file stale", arguments: [
        "Project.swift", "Tuist/ProjectDescriptionHelpers/Module.swift"
    ])
    func stale(edited: String) throws {
        // Given: facts written from the repository.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        try store.write(gathered(root: root))

        // When: one input changes.
        try Data("changed".utf8).write(to: root.appendingPathComponent(edited))

        // Then: loading reports the file stale.
        #expect(throws: GeneratedFactsError.stale(path: "build/armador.json")) { try store.load() }
    }

    @Test("An edited mise.toml loads the facts and calls back with the note", arguments: ["mise.toml"])
    func miseChanged(edited: String) throws {
        // Given: facts written from the repository.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        let facts = gathered(root: root)
        try store.write(facts)

        // When: one mise-side input changes and the facts are loaded.
        try Data("changed".utf8).write(to: root.appendingPathComponent(edited))
        var notes: [String] = []
        let loaded = try store.load { notes.append($0) }

        // Then: the facts are the ones gathered, and the note was given once.
        #expect(loaded == facts)
        #expect(notes == [GeneratedFactsStore.miseChangedNote])
        #expect(notes.first?.contains("mise run generate") == true)
    }

    @Test("Unchanged inputs give no note")
    func noNote() throws {
        // Given: facts written from the repository.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        try store.write(gathered(root: root))

        // When: they are loaded with nothing changed.
        var notes: [String] = []
        _ = try store.load { notes.append($0) }

        // Then: no note.
        #expect(notes.isEmpty)
    }

    @Test("A file of this version whose stamp has another shape is not a document this armador reads")
    func combinedStamp() throws {
        // Given: facts written by this version, then their stamp put in the one-hash shape.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        try store.write(gathered(root: root))
        var document = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: store.file)) as? [String: Any])
        document["stamp"] = ["inputs": ["mise.toml"], "digest": "0000"]
        try JSONSerialization.data(withJSONObject: document).write(to: store.file)

        // When / Then: loading reports it unreadable, whose lines end with the remedy.
        #expect(throws: GeneratedFactsError.unreadable(path: "build/armador.json",
                                                       reason: "it is not a document this armador writes")) {
            try store.load()
        }
    }

    @Test("A file of another version whose shape does not decode is refused as that version's")
    func olderShape() throws {
        // Given: facts written by an older armador, with the stamp in the one-hash shape it wrote.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        try store.write(gathered(root: root, version: "0.1.0"))
        var document = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: store.file)) as? [String: Any])
        document["stamp"] = ["inputs": ["mise.toml"], "digest": "0000"]
        try JSONSerialization.data(withJSONObject: document).write(to: store.file)

        // When / Then: loading names both versions, not a foreign file.
        #expect(throws: GeneratedFactsError.otherVersion(path: "build/armador.json",
                                                         gathered: "0.1.0",
                                                         running: armadorVersion)) { try store.load() }
    }

    @Test("Only an armador older than the one that gathered the file is told to change shells", arguments: [
        ("0.1.10", "0.1.9", true),
        ("0.2.0-rc.1", "0.1.9", true),
        ("0.1.9", "0.1.10", false),
        ("0.1.9", "0.1.9-dev", false),
        ("unknown", "0.1.9", false)
    ])
    func otherVersionRemedy(gathered: String, running: String, older: Bool) {
        // Given: a file gathered by one version and read by another.
        let error = GeneratedFactsError.otherVersion(path: "build/armador.json", gathered: gathered, running: running)

        // When: its lines are read.
        let lines = error.lines

        // Then: the older armador is named as such, with the shell as the remedy; any other gathers again.
        let fault = "✗ build/armador.json was gathered by armador \(gathered); this is armador \(running)"
        #expect(lines == (older
                ? [fault + ", an older one.", GeneratedFactsError.staleShellRemedy]
                : [fault + ".", GeneratedFactsError.remedy]))
        #expect(GeneratedFactsError.staleShellRemedy.contains("mise x -- armador"))
    }

    @Test("A new helper file makes the file stale too")
    func newHelper() throws {
        // Given: facts written from the repository.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        try store.write(gathered(root: root))

        // When: a helper is added.
        try Data("let more".utf8).write(to: root.appendingPathComponent("Tuist/ProjectDescriptionHelpers/More.swift"))

        // Then: the stamp no longer matches.
        #expect(throws: GeneratedFactsError.stale(path: "build/armador.json")) { try store.load() }
    }

    @Test("A file gathered by another armador, or not one at all, is refused")
    func otherVersionOrGarbage() throws {
        // Given: facts written by another version.
        let root = try repository()
        let store = GeneratedFactsStore(root: root)
        try store.write(gathered(root: root, version: "0.0.1"))

        // When / Then: loading names both versions.
        #expect(throws: GeneratedFactsError.otherVersion(path: "build/armador.json",
                                                         gathered: "0.0.1",
                                                         running: armadorVersion)) { try store.load() }

        // Given: a file that is not the document. When / Then: it is unreadable.
        try Data("{}".utf8).write(to: store.file)
        #expect(throws: GeneratedFactsError.self) { try store.load() }
    }
}
