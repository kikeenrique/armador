//
//  TestTreeFilesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// What `check-test-plans` and `test-matrix` both read from the tree: the modules, one rule for both,
/// and the Tuist helpers, subfolders included.
@Suite("TestTreeFiles — the modules and helpers both test-plan commands read")
struct TestTreeFilesTests {
    /// A fresh folder for one test; the caller removes it.
    private static func makeRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("test-tree-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private static func write(_ text: String, to path: String, under root: URL) throws {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    @Test("a module is a folder holding Sources/; a tooling folder with tests and no Sources/ is not")
    func modulesHoldSources() throws {
        // Given: a module, a tooling folder with tests only, a hidden folder and a loose file.
        let root = try Self.makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try Self.write("struct Feature {}\n", to: "Projects/Feature/Sources/Feature.swift", under: root)
        try Self.write("import Testing\n", to: "Projects/Feature/Tests/FeatureTests.swift", under: root)
        try Self.write("import Testing\n", to: "Projects/tools/Tests/ToolTests.swift", under: root)
        try Self.write("x\n", to: "Projects/.hidden/Sources/X.swift", under: root)
        try Self.write("x\n", to: "Projects/README.md", under: root)

        // When: the folders and the modules are read.
        let projects = root.appendingPathComponent("Projects")
        let folders = try TestTreeFiles.folders(in: projects)
        let modules = try TestTreeFiles.modules(in: projects)

        // Then: both visible folders are listed, and only the one with Sources/ is a module.
        #expect(folders == ["Feature": ["Sources", "Tests"], "tools": ["Tests"]])
        #expect(modules == ["Feature": ["Sources", "Tests"]])
    }

    @Test("a missing modules folder reads as nil, and test-matrix names it with the gathered file")
    func missingModulesFolder() throws {
        // Given: a root with no modules folder.
        let root = try Self.makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }

        // When: the modules are read and the command's lines asked for.
        let modules = try TestTreeFiles.modules(in: root.appendingPathComponent("Projects"))
        let missing = try #require(TestMatrix.missingModulesDirectoryLines(modulesDirectory: "Projects", isDirectory: false))
        let present = TestMatrix.missingModulesDirectoryLines(modulesDirectory: "Projects", isDirectory: true)

        // Then: nothing is read, the lines name the folder, the variable and the option, and a present
        // folder goes on to the measurement.
        #expect(modules == nil)
        #expect(missing.first?.hasPrefix("✗ Projects is missing") == true)
        #expect(missing.joined().contains("build/armador.json"))
        #expect(missing.joined().contains("`--projects`"))
        #expect(present == nil)
    }

    @Test("every Swift file under the helpers folder is read, subfolders included, keyed by its path")
    func helpersAreReadRecursively() throws {
        // Given: one helper at the top level, one in a subfolder, and a file that is not Swift.
        let root = try Self.makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try Self.write("top\n", to: "Tuist/ProjectDescriptionHelpers/Module.swift", under: root)
        try Self.write("nested\n", to: "Tuist/ProjectDescriptionHelpers/Targets/Tests.swift", under: root)
        try Self.write("notes\n", to: "Tuist/ProjectDescriptionHelpers/README.md", under: root)

        // When: the helpers are read, and a folder that does not exist.
        let files = try TestTreeFiles.swiftFiles(under: TestTreeFiles.helpersFolder, of: root)
        let none = try TestTreeFiles.swiftFiles(under: "Missing", of: root)

        // Then: both Swift files are read by repository-relative path; a missing folder reads as none.
        #expect(files == [
            "Tuist/ProjectDescriptionHelpers/Module.swift": "top\n",
            "Tuist/ProjectDescriptionHelpers/Targets/Tests.swift": "nested\n"
        ])
        #expect(none.isEmpty)
    }
}
