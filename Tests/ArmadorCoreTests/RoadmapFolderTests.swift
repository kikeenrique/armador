//
//  RoadmapFolderTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("RoadmapFolder")
struct RoadmapFolderTests {
    /// Runs `body` with a repository root that holds a `boards` folder and a `file.md`, removed afterwards.
    private func withRoot(_ body: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("roadmap-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("boards"), withIntermediateDirectories: true)
        try Data().write(to: root.appendingPathComponent("file.md"))
        try body(root)
    }

    @Test("a relative path is read from the root and an absolute one as it is")
    func located() throws {
        try withRoot { root in
            // Given: the folder of the repository, named both ways.
            let folder = root.appendingPathComponent("boards")

            // When: each is located.
            let relative = try RoadmapFolder.locate("boards", root: root)
            let absolute = try RoadmapFolder.locate(folder.path, root: root)

            // Then: both give the same folder.
            #expect(relative.path == folder.path)
            #expect(absolute.path == folder.path)
        }
    }

    @Test("a folder's path from the root is the same typed relative or absolute, and climbs when it is outside")
    func rootRelative() {
        // Given: a repository root.
        let root = URL(fileURLWithPath: "/nowhere/app")

        // When/Then: a folder inside it typed three ways, and one beside it.
        #expect(RoadmapFolder.rootRelativePath("documentation/roadmap/", root: root) == "documentation/roadmap")
        #expect(RoadmapFolder.rootRelativePath("/nowhere/app/documentation/roadmap", root: root) == "documentation/roadmap")
        #expect(RoadmapFolder.rootRelativePath("/nowhere/app/documentation/roadmap/", root: root) == "documentation/roadmap")
        #expect(RoadmapFolder.rootRelativePath("/nowhere/app-2/boards", root: root) == "../app-2/boards")
    }

    @Test("a path that is no folder is refused with a line that names it as typed")
    func refused() throws {
        try withRoot { root in
            // Given/When/Then: a missing folder, relative and absolute, and a file.
            #expect(throws: RoadmapFolderError.missing("nope")) { try RoadmapFolder.locate("nope", root: root) }
            #expect(throws: RoadmapFolderError.missing("/nope")) { try RoadmapFolder.locate("/nope", root: root) }
            #expect(throws: RoadmapFolderError.notAFolder("file.md")) { try RoadmapFolder.locate("file.md", root: root) }
        }
        #expect(RoadmapFolderError.missing("nope").message == "✗ roadmap: the folder nope does not exist")
        #expect(RoadmapFolderError.notAFolder("file.md").message == "✗ roadmap: file.md is not a folder")
    }
}
