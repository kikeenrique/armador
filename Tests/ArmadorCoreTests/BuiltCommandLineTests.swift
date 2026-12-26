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

    /// Runs the built `armador` in an empty repository, where `build/armador.json` does not exist, and
    /// returns its two output streams as one text and its exit code.
    private static func armador(_ arguments: [String]) async throws -> (output: String, exitCode: Int32) {
        let products = Bundle(for: Marker.self).bundleURL
        let candidates = [products, products.deletingLastPathComponent()].map { $0.appendingPathComponent("armador").path }
        let executable = try #require(candidates.first { FileManager.default.isExecutableFile(atPath: $0) },
                                      "no armador beside the test bundle: \(candidates)")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        do {
            let output = try await Shell.run(executable,
                                             arguments,
                                             environment: ["MISE_PROJECT_ROOT": root.path, "ARMADOR_FACTS": ""],
                                             echo: false,
                                             stream: false)
            return (output, 0)
        } catch let error as CommandError {
            return (error.output, error.exitCode)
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
}
