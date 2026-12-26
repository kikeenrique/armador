//
//  CodeStyleHeadersTests+Run.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension CodeStyleHeadersTests {
    @Suite("code-style-headers — arguments, check and fix")
    struct Run {
        @Test("the first --check or --fix is the mode, the rest are paths, none means the default surface")
        func parse() throws {
            // Given/When: a mode with paths, a mode alone, and no mode.
            let withPaths = try CodeStyleHeaders.parse(["A", "--fix", "B"])
            let alone = try CodeStyleHeaders.parse(["--check"])

            // Then: the mode and the paths; the defaults; a usage error.
            #expect(withPaths.mode == .fix)
            #expect(withPaths.paths == ["A", "B"])
            #expect(alone.mode == .check)
            #expect(alone.paths == ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts", "tools"])
            #expect(throws: CodeStyleHeaderError.missingMode) {
                try CodeStyleHeaders.parse(["A"])
            }
            #expect(CodeStyleHeaderError.missingMode.message == "Usage: armador code-style-headers --fix|--check [paths...]")
        }

        @Test("a checkout under a directory named tmp is still checked; only tmp below the root is skipped")
        func excludedNamesCountBelowTheRootOnly() throws {
            // Given: a root that itself sits under a `tmp` directory, with one stale file in its
            // sources and one in its own `tmp`.
            let base = FileManager.default.temporaryDirectory.appendingPathComponent("headers-\(UUID().uuidString)")
            let root = base.appendingPathComponent("tmp/checkout")
            let sources = root.appendingPathComponent("Projects/Kit/Sources")
            try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: root.appendingPathComponent("tmp"), withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: base) }
            try "struct Stale {}\n".write(to: sources.appendingPathComponent("Stale.swift"), atomically: true, encoding: .utf8)
            try "struct Scratch {}\n".write(
                to: root.appendingPathComponent("tmp/Scratch.swift"),
                atomically: true,
                encoding: .utf8
            )

            // When: the whole root is checked.
            let checked = try CodeStyleHeaders.run(mode: .check,
                                                   paths: ["."],
                                                   root: root,
                                                   formatter: CodeStyleHeadersTests.formatter)

            // Then: the source file is listed and the root's own scratch file is not.
            #expect(checked == ["Projects/Kit/Sources/Stale.swift"])
        }

        @Test("--check lists the stale files and writes nothing; --fix rewrites them; excluded trees are skipped")
        func checkThenFix() throws {
            // Given: a root with one good file, one stale file, and a stale file under a Derived directory.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("headers-\(UUID().uuidString)")
            let sources = root.appendingPathComponent("Projects/Kit/Sources")
            try FileManager.default.createDirectory(at: sources.appendingPathComponent("Derived"),
                                                    withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            let good = CodeStyleHeadersTests.header("Good.swift", "Kit", 2026) + "\nstruct Good {}\n"
            try good.write(to: sources.appendingPathComponent("Good.swift"), atomically: true, encoding: .utf8)
            try "struct Stale {}\n".write(to: sources.appendingPathComponent("Stale.swift"), atomically: true, encoding: .utf8)
            try "struct Gen {}\n".write(
                to: sources.appendingPathComponent("Derived/Gen.swift"),
                atomically: true,
                encoding: .utf8
            )

            // When: the tree is checked, then fixed, then checked again.
            let formatter = CodeStyleHeadersTests.formatter
            let checked = try CodeStyleHeaders.run(mode: .check, paths: ["Projects"], root: root, formatter: formatter)
            let staleAfterCheck = try String(contentsOf: sources.appendingPathComponent("Stale.swift"), encoding: .utf8)
            _ = try CodeStyleHeaders.run(mode: .fix, paths: ["Projects"], root: root, formatter: formatter)
            let rechecked = try CodeStyleHeaders.run(mode: .check, paths: ["Projects"], root: root, formatter: formatter)

            // Then: only the stale file is listed, untouched by the check, and clean after the fix.
            #expect(checked == ["Projects/Kit/Sources/Stale.swift"])
            #expect(staleAfterCheck == "struct Stale {}\n")
            #expect(rechecked.isEmpty)
            #expect(try String(contentsOf: sources.appendingPathComponent("Derived/Gen.swift"), encoding: .utf8) ==
                "struct Gen {}\n")
        }

        @Test("a missing path is an error naming it")
        func missingPath() {
            // Given/When/Then: a path that does not exist under the root.
            let root = FileManager.default.temporaryDirectory
            #expect(throws: CodeStyleHeaderError.missingPath("no-such-\(0)")) {
                try CodeStyleHeaders.swiftFiles(in: ["no-such-\(0)"], root: root)
            }
            #expect(CodeStyleHeaderError.missingPath("x").message == "Path does not exist: x")
        }

        @Test("the mismatch block names each file and the fix command")
        func failureLines() {
            // Given/When: two stale files.
            let lines = CodeStyleHeaders.failureLines(mismatches: ["a.swift", "b.swift"])

            // Then: the heading, one indented line each, the advice.
            #expect(lines == [
                "Code style headers need updating:",
                "  - a.swift",
                "  - b.swift",
                "Run `mise run code-style-fix` to update them."
            ])
        }
    }
}
