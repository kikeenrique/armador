//
//  FixtureCopiesOptions.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore

/// `--fixture-copies <folder>` and `--fixture-copies-each <n>`, one group so `test` and `test-parts`
/// read and forward the same two options (``FixtureCopiesPlan``; specs/build-and-commands.md
/// § `armador test` — options, banner, exit codes, *Fixture copies*).
struct FixtureCopiesOptions: ParsableArguments {
    /// The UI tests' per-launch data, copied by armador because a sandboxed runner cannot always copy it.
    @Option(name: .customLong("fixture-copies"),
            help: ArgumentHelp("""
            Copy each subfolder of <folder> (relative to the repository root) into \
            build/TestFixtures-<label>/<subfolder>-<n> before the run, emptied first; the test process \
            reads that folder's path from ARMADOR_FIXTURE_COPIES.
            """, valueName: "folder"))
    var folder: String?

    @Option(name: .customLong("fixture-copies-each"),
            help: ArgumentHelp("Copies of each fixture --fixture-copies makes (default: 1).", valueName: "n"))
    var each: Int?

    /// The two options as a child `armador test` takes them, only those typed.
    var arguments: [String] {
        var arguments: [String] = []
        if let folder {
            arguments.append("--fixture-copies=\(folder)")
        }
        if let each {
            arguments.append("--fixture-copies-each=\(each)")
        }
        return arguments
    }
}
