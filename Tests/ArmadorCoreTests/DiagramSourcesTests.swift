//
//  DiagramSourcesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `diagrams`: finding the Mermaid sources, where each renders to, the mmdr argv, and finding mmdr.
@Suite("diagrams — sources, targets and mmdr")
struct DiagramSourcesTests {
    /// A `Projects/` tree: Kit with two sources and a catalog, Bare with a source and no catalog,
    /// Empty with none. Removed by the caller.
    static func makeProjects() throws -> URL {
        let projects = FileManager.default.temporaryDirectory.appendingPathComponent("diagrams-\(UUID().uuidString)/Projects")
        let fileManager = FileManager.default
        for directory in ["Kit/Sources/Kit.docc", "Kit/Sources/Diagrams/Deep", "Bare/Sources", "Empty/Sources"] {
            try fileManager.createDirectory(at: projects.appendingPathComponent(directory), withIntermediateDirectories: true)
        }
        for file in [
            "Kit/Sources/Diagrams/b.mmd",
            "Kit/Sources/Diagrams/Deep/a.mmd",
            "Kit/Sources/notes.md",
            "Bare/Sources/c.mmd"
        ] {
            try Data("graph TD\n".utf8).write(to: projects.appendingPathComponent(file))
        }
        return projects
    }

    @Test("modules with .mmd sources are found by name, their sources sorted; a filter keeps one")
    func modules() throws {
        // Given: the three-module tree.
        let projects = try Self.makeProjects()
        defer { try? FileManager.default.removeItem(at: projects.deletingLastPathComponent()) }

        // When: every module, then one, then an unknown one, is discovered.
        let all = DiagramSources.modules(projectsDirectory: projects)
        let kit = DiagramSources.modules(projectsDirectory: projects, filter: "Kit")
        let none = DiagramSources.modules(projectsDirectory: projects, filter: "Nope")

        // Then: Bare and Kit, in name order, Empty left out; the filter narrows; an unknown filter finds none.
        #expect(all.map(\.name) == ["Bare", "Kit"])
        #expect(all.map(\.sources.count) == [1, 2])
        #expect(kit.map(\.name) == ["Kit"])
        #expect(kit.first?.sources.map(\.lastPathComponent) == ["a.mmd", "b.mmd"])
        #expect(none.isEmpty)
        #expect(DiagramSources.listLines(all) == ["  Bare: 1 diagram(s)", "  Kit: 2 diagram(s)"])
        #expect(DiagramSources.listLines([]) == ["No modules have .mmd diagram files."])
    }

    @Test("a source renders into its Sources' catalog Resources as <name>.png; no catalog, no target")
    func targets() throws {
        // Given: the tree, a deep Kit source and the Bare source.
        let projects = try Self.makeProjects()
        defer { try? FileManager.default.removeItem(at: projects.deletingLastPathComponent()) }
        let deep = projects.appendingPathComponent("Kit/Sources/Diagrams/Deep/a.mmd")

        // When: their resource directories are resolved.
        let resources = try #require(DiagramSources.resourcesDirectory(for: deep))
        let bare = DiagramSources.resourcesDirectory(for: projects.appendingPathComponent("Bare/Sources/c.mmd"))

        // Then: Kit.docc/Resources/a.png, rendered by mmdr's -i/-o/-e png; Bare has none.
        #expect(resources.path.hasSuffix("Kit/Sources/Kit.docc/Resources"))
        let png = DiagramSources.pngFile(for: deep, in: resources)
        #expect(png.lastPathComponent == "a.png")
        #expect(DiagramSources.mmdrArguments(source: deep, png: png) == ["-i", deep.path, "-o", png.path, "-e", "png"])
        #expect(bare == nil)
    }

    @Test("a program is found in PATH order, skipping empty entries; absent everywhere is nil")
    func searchPath() {
        // Given: a PATH whose second directory holds the program.
        let executables: Set = ["/b/mmdr", "/c/mmdr"]

        // When/Then: the first match wins; an empty or missing PATH finds nothing.
        #expect(ExecutableSearchPath.locate("mmdr", path: "/a::/b:/c") { executables.contains($0) } == "/b/mmdr")
        #expect(ExecutableSearchPath.locate("mmdr", path: "/a") { executables.contains($0) } == nil)
        #expect(ExecutableSearchPath.locate("mmdr", path: nil) { executables.contains($0) } == nil)
    }
}
