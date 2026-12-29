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
}
