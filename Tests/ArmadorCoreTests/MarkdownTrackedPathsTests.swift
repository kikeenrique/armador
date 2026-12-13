//
//  MarkdownTrackedPathsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("Markdown tracked paths")
struct MarkdownTrackedPathsTests {
    private static let paths = MarkdownTrackedPaths(files: ["AGENTS.md", "documentation/specs/a.md"])

    @Test("a tracked file, every folder above it and the root are linkable",
          arguments: ["AGENTS.md", "documentation/specs/a.md", "documentation/specs", "documentation", "."])
    func linkable(path: String) {
        // Given/When/Then: each path is a tracked file or holds one.
        #expect(Self.paths.contains(path))
    }

    @Test("an untracked file, an empty folder and a partial name are not linkable",
          arguments: ["documentation/specs/b.md", "documentation/plans", "documentation/spec", "AGENTS"])
    func notLinkable(path: String) {
        // Given/When/Then: none of these is tracked or holds a tracked file.
        #expect(!Self.paths.contains(path))
    }

    @Test("the dead-link pass reads the tracked index as its existence predicate")
    func drivesTheLinkCheck() {
        // Given: a page linking a tracked file, its folder and an untracked file.
        let text = "[a](specs/a.md) [s](specs/) [b](specs/b.md)"

        // When: the page is checked against the tracked index.
        let findings = MarkdownLinkCheck.findings(path: "documentation/x.md", text: text) { Self.paths.contains($0) }

        // Then: only the untracked file is dead.
        #expect(findings.map(\.message) == ["dead link → specs/b.md"])
    }
}
