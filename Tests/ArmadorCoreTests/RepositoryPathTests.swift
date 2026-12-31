//
//  RepositoryPathTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("RepositoryPath")
struct RepositoryPathTests {
    private let root = URL(fileURLWithPath: "/nowhere/app")

    @Test("a relative path is read from the repository root")
    func relative() {
        // Given / When: a page named from the root.
        let url = RepositoryPath.url("documentation/reference/test-matrix.md", root: root)

        // Then: it is the root's.
        #expect(url.path == "/nowhere/app/documentation/reference/test-matrix.md")
    }

    @Test("an absolute path is used as it is, inside the repository and outside it",
          arguments: ["/nowhere/app/documentation/reference/test-matrix.md", "/elsewhere/page.md"])
    func absolute(path: String) {
        // Given / When: a page named by its whole path.
        let url = RepositoryPath.url(path, root: root)

        // Then: the root is not put before it.
        #expect(url.path == path)
    }

    @Test("a path from the root is the typed one when relative, and loses the root when absolute", arguments: [
        ("Code/Modules", "Code/Modules"),
        ("/nowhere/app/Code/Modules", "Code/Modules"),
        ("/nowhere/app/Code/Modules/", "Code/Modules"),
        ("/nowhere/app/Code/../Modules", "Modules"),
        ("/nowhere/app", "")
    ])
    func fromRoot(path: String, expected: String) {
        // Given / When / Then: no folder above the repository is left in the text.
        #expect(RepositoryPath.fromRoot(path, root: root) == expected)
    }

    @Test("an absolute path outside the repository has no path from the root",
          arguments: ["/elsewhere/Modules", "/nowhere/app-2/Modules", "/nowhere/app/../Modules", "/nowhere"])
    func outside(path: String) {
        // Given / When / Then: a folder whose name only starts like the root's is outside too.
        #expect(RepositoryPath.fromRoot(path, root: root) == nil)
    }

    @Test("a path typed through a symbolic link is in the repository, its last folder not created yet")
    func throughALink() throws {
        // Given: a repository, and a link to it beside it.
        let manager = FileManager.default
        let base = manager.temporaryDirectory.appendingPathComponent("repository-path-\(UUID().uuidString)")
        defer { try? manager.removeItem(at: base) }
        let repository = base.appendingPathComponent("app")
        let link = base.appendingPathComponent("link")
        try manager.createDirectory(at: repository.appendingPathComponent("guide"), withIntermediateDirectories: true)
        try manager.createSymbolicLink(at: link, withDestinationURL: repository)

        // When: a folder is named through the link, and one through the real path from the link's side.
        let throughLink = RepositoryPath.fromRoot(link.path + "/guide/graphs", root: repository)
        let throughRepository = RepositoryPath.fromRoot(repository.path + "/guide/graphs", root: link)

        // Then: both are the repository's.
        #expect(throughLink == "guide/graphs")
        #expect(throughRepository == "guide/graphs")
    }
}
