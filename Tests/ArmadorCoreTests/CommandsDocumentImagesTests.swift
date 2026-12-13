//
//  CommandsDocumentImagesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("CommandsDocumentImages — each section opens with its own diagram")
struct CommandsDocumentImagesTests {
    private static let diagrams = [
        CommandsGraphDiagram(title: "Generate & install", slug: "generate-and-install", nodes: [], edges: []),
        CommandsGraphDiagram(title: "Build", slug: "build", nodes: [], edges: [])
    ]

    private static let buildLine = "![Build — how the commands depend on each other](commands-graph/build.svg)"
    private static let installLine =
        "![Generate & install — how the commands depend on each other](commands-graph/generate-and-install.svg)"

    /// A page whose Build section is `build` and whose other sections are right.
    private static func page(build: String) -> String {
        """
        # Commands

        Each section opens with its diagram; the key is [here](commands-graph/).

        ## Generate & install

        \(installLine)

        ```bash
        mise install
        ```

        ## Build

        \(build)

        ## CI boards

        ```bash
        gh run list
        ```
        """
    }

    @Test("every section with a diagram opening with exactly its own image line passes")
    func correctPlacement() {
        // Given: a page where both sections with a diagram open with their image line, and the
        // section without one links none.
        let document = Self.page(build: "\(Self.buildLine)\n\n```bash\nmise run build ios\n```")

        // When: the page is checked.
        let images = CommandsDocumentImages(document: document, diagrams: Self.diagrams, directory: "commands-graph")

        // Then: there is nothing to fix.
        #expect(images.problems.isEmpty, "unexpected: \(images.problems)")
    }

    @Test("a section with a diagram that shows no image fails, naming the section and the line")
    func missingImage() {
        // Given: a Build section that goes straight to its code block.
        let document = Self.page(build: "```bash\nmise run build ios\n```")

        // When: the page is checked.
        let images = CommandsDocumentImages(document: document, diagrams: Self.diagrams, directory: "commands-graph")

        // Then: only Build is reported, with the line it needs.
        #expect(images.problems == [.missingImage(section: "Build", expected: Self.buildLine)])
        #expect(images.problems.first?.description.contains("§ Build") == true)
    }

    @Test("an image line pointing at a slug no group draws fails, naming the section and the slug")
    func wrongSlug() {
        // Given: a Build section whose image line points at a misspelt diagram.
        let wrong = "![Build — how the commands depend on each other](commands-graph/biuld.svg)"
        let document = Self.page(build: wrong)

        // When: the page is checked.
        let images = CommandsDocumentImages(document: document, diagrams: Self.diagrams, directory: "commands-graph")

        // Then: Build lacks its own line, and the dead link is reported against it.
        #expect(images.problems == [
            .missingImage(section: "Build", expected: Self.buildLine),
            .unknownImage(section: "Build", slug: "biuld")
        ])
    }

    @Test("an image line that is not the first content line under the heading fails")
    func imageNotFirst() {
        // Given: a Build section whose image comes after its prose.
        let document = Self.page(build: "Compile-only.\n\n\(Self.buildLine)")

        // When: the page is checked.
        let images = CommandsDocumentImages(document: document, diagrams: Self.diagrams, directory: "commands-graph")

        // Then: Build is reported as having its image in the wrong place.
        #expect(images.problems == [.imageNotFirst(section: "Build", expected: Self.buildLine)])
    }

    @Test("a section linking another section's diagram fails, even without a diagram of its own")
    func foreignImage() {
        // Given: a correct page plus a CI boards section that also shows Build's diagram.
        let document = Self.page(build: Self.buildLine) + "\n\n\(Self.buildLine)\n"

        // When: the page is checked.
        let images = CommandsDocumentImages(document: document, diagrams: Self.diagrams, directory: "commands-graph")

        // Then: CI boards is reported for linking Build's diagram.
        #expect(images.problems == [.foreignImage(section: "CI boards", slug: "build")])
    }

    @Test("a section linking its own diagram twice fails")
    func duplicateImage() {
        // Given: a Build section that repeats its image line further down.
        let document = Self.page(build: "\(Self.buildLine)\n\nCompile-only.\n\n\(Self.buildLine)")

        // When: the page is checked.
        let images = CommandsDocumentImages(document: document, diagrams: Self.diagrams, directory: "commands-graph")

        // Then: the repeat is reported.
        #expect(images.problems == [.duplicateImage(section: "Build", slug: "build")])
    }
}
