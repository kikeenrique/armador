//
//  RepositoryPathOptionsTests.swift
//  Armador · ArmadorCommandTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Foundation
import Testing
@testable import armador

/// The options that name a file or a folder, read from the command line as a person types them.
@Suite("Options that take a path from the repository root or an absolute one")
struct RepositoryPathOptionsTests {
    private let root = URL(fileURLWithPath: "/nowhere/app")

    @Test("measures --doc", arguments: [
        ("notes/measures.md", "/nowhere/app/notes/measures.md"),
        ("/nowhere/app/notes/measures.md", "/nowhere/app/notes/measures.md"),
        ("/elsewhere/measures.md", "/elsewhere/measures.md")
    ])
    func measuresDocument(typed: String, expected: String) throws {
        // Given / When: the history page is named on the command line.
        let command = try #require(MeasuresCommand.parseAsRoot(["--doc", typed]) as? MeasuresCommand)

        // Then: a relative path starts at the root, and an absolute one is used as it is.
        #expect(command.documentURL(root: root).path == expected)
    }

    @Test("markdown-check reads an absolute path inside the repository as the relative one, and refuses one outside")
    func markdownCheckPaths() throws {
        // Given: a relative path, an absolute one of the repository, and the repository itself.
        let typed = ["notes/a.md", "/nowhere/app/notes/b.md", "/nowhere/app"]
        let command = try #require(MarkdownCheckCommand.parseAsRoot(typed) as? MarkdownCheckCommand)

        // When / Then: each is the path git lists the file under, which links are resolved against.
        #expect(try command.rootedPaths(root: root) == ["notes/a.md", "notes/b.md", "."])

        // Given / When / Then: a path outside the repository names no tracked file, so it is refused.
        let outside = try #require(MarkdownCheckCommand.parseAsRoot(["/elsewhere/c.md"]) as? MarkdownCheckCommand)
        #expect(throws: ValidationError.self) { try outside.rootedPaths(root: root) }
    }

    @Test("commands-graph --tasks, --sources, --document and --output", arguments: [
        ("some/place", "/nowhere/app/some/place"),
        ("/nowhere/app/some/place", "/nowhere/app/some/place"),
        ("/elsewhere/place", "/elsewhere/place")
    ])
    func commandsGraphPaths(typed: String, expected: String) throws {
        // Given / When: every path of the command is named on the command line.
        let arguments = ["--tasks", "--sources", "--document", "--output"].flatMap { [$0, typed] }
        let command = try #require(CommandsGraphCommand.parseAsRoot(arguments) as? CommandsGraphCommand)

        // Then: none has the root put before an absolute path.
        #expect(command.tasksURL(root: root).path == expected)
        #expect(command.sourcesURL(root: root).path == expected)
        #expect(command.documentURL(root: root).path == expected)
        #expect(command.outputURL(root: root).path == expected)
    }

    @Test("commands-graph links its diagrams from the page, however the two paths are typed", arguments: [
        ("guide/commands.md", "guide/graphs"),
        ("/nowhere/app/guide/commands.md", "guide/graphs"),
        ("guide/commands.md", "/nowhere/app/guide/graphs"),
        ("/elsewhere/commands.md", "/elsewhere/graphs"),
        ("commands.md", "graphs")
    ])
    func commandsGraphLink(document: String, output: String) throws {
        // Given: a page and a folder of diagrams beside it.
        let command = try #require(CommandsGraphCommand.parseAsRoot(["--document", document, "--output", output])
            as? CommandsGraphCommand)

        // When / Then: the link is the folder's name, never a path of this machine.
        #expect(try command.linkDirectory(root: root) == "graphs")
    }

    @Test("commands-graph refuses a folder of diagrams that is not below the page's", arguments: [
        "other/graphs", "/elsewhere/graphs", "guide", "guided/graphs"
    ])
    func commandsGraphLinkRefused(output: String) throws {
        // Given: a page, and a folder beside its own, outside the repository, or its own.
        let command = try #require(CommandsGraphCommand.parseAsRoot(["--document", "guide/commands.md", "--output", output])
            as? CommandsGraphCommand)

        // When / Then: no link from the page can name it, so the command stops.
        #expect(throws: ValidationError.self) { try command.linkDirectory(root: root) }
    }

    @Test("test-matrix --projects and --manifests are the path from the root, relative or absolute", arguments: [
        ("Code/Modules", "Code/Modules"),
        ("/nowhere/app/Code/Modules", "Code/Modules")
    ])
    func matrixFolders(typed: String, expected: String) throws {
        // Given / When: both folders are named on the command line.
        let command = try #require(TestMatrixCommand.parseAsRoot(["--projects", typed, "--manifests", typed])
            as? TestMatrixCommand)

        // Then: the text that starts every source path is relative to the root.
        #expect(try command.typedProjects(root: root) == expected)
        #expect(try command.typedManifests(root: root) == expected)
    }

    @Test("test-matrix refuses a modules or a helpers folder outside the repository", arguments: [
        "/elsewhere/Modules", "/nowhere/app-2/Modules", "/nowhere/app"
    ])
    func matrixFoldersRefused(typed: String) throws {
        // Given: folders no path from the root names.
        let command = try #require(TestMatrixCommand.parseAsRoot(["--projects", typed, "--manifests", typed])
            as? TestMatrixCommand)

        // When / Then: each stops the command as a usage error.
        #expect(throws: ValidationError.self) { try command.typedProjects(root: root) }
        #expect(throws: ValidationError.self) { try command.typedManifests(root: root) }
    }

    @Test("generate --workspace-dir is the path from the root, relative or absolute", arguments: [
        ("App/Tuist", "App/Tuist"),
        ("./App/", "App"),
        ("/nowhere/app/App/Tuist", "App/Tuist"),
        ("/nowhere/app", "")
    ])
    func workspaceDirectory(typed: String, expected: String) throws {
        // Given / When: the manifests' folder is named on the command line.
        let command = try #require(GenerateCommand.parseAsRoot(["--workspace-dir", typed]) as? GenerateCommand)

        // Then: the facts record it from the root.
        #expect(try command.typedTuistDirectory(root: root) == expected)
    }

    @Test("generate refuses a manifests' folder outside the repository")
    func workspaceDirectoryRefused() throws {
        // Given: a folder the facts could not record from the root.
        let command = try #require(GenerateCommand.parseAsRoot(["--workspace-dir", "/elsewhere/App"]) as? GenerateCommand)

        // When / Then: the command stops as a usage error.
        #expect(throws: ValidationError.self) { try command.typedTuistDirectory(root: root) }
    }
}
