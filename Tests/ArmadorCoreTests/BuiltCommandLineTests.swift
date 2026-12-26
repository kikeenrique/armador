//
//  BuiltCommandLineTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore
import Testing

/// What the built `armador` prints for a command line, which no function of the libraries shows: when
/// ArgumentParser validates, and what it adds to a help. `swift test` builds the executable beside the
/// test bundle.
@Suite("The built armador's help and roadmap")
struct BuiltCommandLineTests {
    /// Locates the test bundle.
    private final class Marker {
    }

    /// A finished board and another board that links to it.
    private static let boards = [
        "documentation/roadmap/net.md": "---\nfeature: Net\nbranch: main\n---\n# Net\n\n- [x] **Done**\n",
        "documentation/roadmap/other.md": "---\nfeature: Other\nbranch: main\n---\n# Other\n\n- [ ] `ready` See [net](net.md)\n"
    ]

    /// Runs the built `armador` in a repository that holds only `files` (each text by its path), where
    /// `build/armador.json` does not exist, and returns its two output streams as one text and its exit
    /// code. `<root>` stands for the repository's absolute path, in an argument and in the output.
    private static func armador(_ arguments: [String],
                                files: [String: String] = [:]) async throws -> (output: String, exitCode: Int32) {
        let products = Bundle(for: Marker.self).bundleURL
        let candidates = [products, products.deletingLastPathComponent()].map { $0.appendingPathComponent("armador").path }
        let executable = try #require(candidates.first { FileManager.default.isExecutableFile(atPath: $0) },
                                      "no armador beside the test bundle: \(candidates)")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for (path, text) in files {
            let file = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: file, atomically: true, encoding: .utf8)
        }
        if !files.isEmpty {
            // `roadmap rotate` lists the tracked files, which only a git repository can answer.
            try await Shell.run("git", ["-C", root.path, "init", "--quiet"], echo: false, stream: false)
        }
        do {
            let output = try await Shell.run(executable,
                                             arguments.map { $0.replacingOccurrences(of: "<root>", with: root.path) },
                                             environment: ["MISE_PROJECT_ROOT": root.path, "ARMADOR_FACTS": ""],
                                             echo: false,
                                             stream: false)
            return (output.replacingOccurrences(of: root.path, with: "<root>"), 0)
        } catch let error as CommandError {
            return (error.output.replacingOccurrences(of: root.path, with: "<root>"), error.exitCode)
        }
    }

    @Test("a help prints with no error where the facts are missing, a platform typed or not", arguments: [
        ["sim-logs", "--help"], ["build", "ios", "--help"], ["status", "ios", "-h"], ["snapshot-record", "Kit", "--help"]
    ])
    func helpWithoutFacts(arguments: [String]) async throws {
        // Given/When: the help asked for where no command could run.
        let result = try await Self.armador(arguments)

        // Then: the help is the whole output.
        #expect(result.output.hasPrefix("OVERVIEW: "), "\(result.output.prefix(200))")
        #expect(result.exitCode == 0)
    }

    @Test("each command's help lists the platforms it takes and no other list", arguments: PlatformCommand.allCases)
    func helpListsOwnPlatforms(command: PlatformCommand) async throws {
        // Given/When: the command's help, its wrapped lines joined.
        let result = try await Self.armador([command.rawValue, "--help"])
        let help = result.output.split(whereSeparator: \.isWhitespace).joined(separator: " ")

        // Then: its own platforms, and not the values ArgumentParser would list for the whole type.
        #expect(help.contains(command.platforms.map(\.rawValue).joined(separator: " | ") + "."), "\(help)")
        #expect(!help.contains("(values: ios"), "\(help)")
    }

    @Test("roadmap show fails on a folder that does not exist and names it")
    func missingRoadmap() async throws {
        // Given/When: a repository without the folder.
        let result = try await Self.armador(["roadmap", "show", "--directory", "documentation/nope"])

        // Then: one line and exit 1, never an empty board.
        #expect(result.output == "✗ roadmap: the folder documentation/nope does not exist\n")
        #expect(result.exitCode == 1)
    }

    @Test("roadmap show names in its heading the folder it reads",
          arguments: ["documentation/roadmap", "<root>/documentation/roadmap/"])
    func headingNamesTheFolder(directory: String) async throws {
        // Given/When: the boards read from a folder typed relative, and absolute with a closing slash.
        let result = try await Self.armador(["roadmap", "show", "--directory", directory], files: Self.boards)

        // Then: the heading is that folder, as typed, with one closing slash.
        let folder = directory.hasSuffix("/") ? directory : directory + "/"
        #expect(result.output.hasPrefix("ROADMAP  —  \(folder)  (generated"), "\(result.output)")
        #expect(result.exitCode == 0)
    }

    @Test("roadmap rotate plans the same rotation for an absolute folder as for the relative one")
    func rotateTakesAnAbsoluteFolder() async throws {
        // Given: a finished board another board links to.
        let rotate = ["roadmap", "rotate", "net", "TASK-0001", "--dry-run", "--directory"]

        // When: its rotation is planned with the folder typed both ways.
        let relative = try await Self.armador(rotate + ["documentation/roadmap"], files: Self.boards)
        let absolute = try await Self.armador(rotate + ["<root>/documentation/roadmap"], files: Self.boards)

        // Then: both find the board, and re-point the link by its path from the repository root.
        #expect(relative.exitCode == 0, "\(relative.output)")
        #expect(relative.output.contains("relink  documentation/roadmap/other.md:7: net.md → "), "\(relative.output)")
        // Each line opens with the second it was printed in, which may differ between the runs.
        let plans = [relative, absolute].map { result in
            result.output.split(separator: "\n").map { $0.drop { $0 != " " } }
        }
        #expect(plans[1] == plans[0])
        #expect(absolute.exitCode == 0)
    }

    @Test("roadmap rotate fails on a folder that does not exist and names it")
    func rotateMissingFolder() async throws {
        // Given/When: a repository without the folder.
        let result = try await Self.armador(["roadmap", "rotate", "net", "TASK-0001", "--directory", "/nope"])

        // Then: the line `roadmap show` prints, and exit 1.
        #expect(result.output == "✗ roadmap: the folder /nope does not exist\n")
        #expect(result.exitCode == 1)
    }
}
