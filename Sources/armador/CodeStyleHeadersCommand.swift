//
//  CodeStyleHeadersCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador code-style-headers --check|--fix [paths…]` — verify (`--check`) or apply (`--fix`) the
//  module-aware Swift file headers over the paths, default the surface `code-style-check` verifies.
//  The header, the file walk and the run are ArmadorCore (`CodeStyleHeaderFormatter`,
//  `CodeStyleHeaders`); this command moves to the repo root (paths are relative to it) and prints.
//
//  The arguments are read by hand, as the script did: the first `--check` / `--fix` is the mode,
//  everything else a path. A mismatch prints the `Code style headers need updating:` block raw on
//  stderr — one `  - <path>` line per file, then the `mise run code-style-fix` advice — and exits 1;
//  so do a missing mode (the usage line) and a missing path.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct CodeStyleHeadersCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "code-style-headers",
        abstract: "Check (--check) or apply (--fix) the module-aware Swift file headers."
    )

    @Argument(parsing: .allUnrecognized, help: "--check | --fix, then paths relative to the repo root.")
    var arguments: [String] = []

    /// Writes `lines` raw on stderr, each ended by a newline.
    private static func writeStandardError(_ lines: [String]) {
        FileHandle.standardError.write(Data(lines.map { $0 + "\n" }.joined().utf8))
    }

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ code-style-headers: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let formatter = CodeStyleHeaderFormatter(currentYear: CodeStyleHeaders.currentYear())
        let mismatches: [String]
        do {
            let (mode, paths) = try CodeStyleHeaders.parse(arguments)
            mismatches = try CodeStyleHeaders.run(mode: mode, paths: paths, root: root, formatter: formatter)
        } catch let error as CodeStyleHeaderError {
            Self.writeStandardError([error.message])
            throw ExitCode(1)
        } catch {
            Self.writeStandardError([error.localizedDescription])
            throw ExitCode(1)
        }
        guard mismatches.isEmpty else {
            Self.writeStandardError(CodeStyleHeaders.failureLines(mismatches: mismatches))
            throw ExitCode(1)
        }
    }
}
