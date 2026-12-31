//
//  FactsAccess.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The one place the executable reads `build/armador.json`: the loader `AppContextStore` runs on first
//  use, and the check a command that needs the app's facts makes before any work.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

enum FactsAccess {
    /// The variable that points armador at a gathered file elsewhere than `build/armador.json`, its
    /// inputs still read under the project root; for trying a checkout without writing into it.
    static let fileVariable = "ARMADOR_FACTS"

    /// The commands that read no app fact, so run without `build/armador.json`: `generate` writes it,
    /// `machine` reports it as one of its checks, `config` applies the app's table only when the facts
    /// load, `version` reads the clock and git's tags, `game-center` requires them itself unless it is
    /// `--offline`, and the rest work on the toolchain, the support files, the documents or a test record
    /// alone.
    static let commandsWithoutFacts: Set<String> = [
        "generate", "config", "machine", "support-write", "support-check", "xcode-locate",
        "xcode-pin", "roadmap", "clean-scratch", "markdown-check", "deps-outdated", "commands-graph",
        "axquery", "manifest-check", "measures", "sim-grant-microphone", "sim-restart-core",
        "test-report", "test-session", "version", "game-center", "help"
    ]

    /// Whether this process's command line asks for a help or the version (`HelpRequest`).
    private static var isHelpRequested: Bool {
        HelpRequest.isTyped(in: Array(CommandLine.arguments.dropFirst()))
    }

    /// The store for this process: the project root, and the file `ARMADOR_FACTS` names when set.
    static func store(environment: [String: String] = ProcessInfo.processInfo.environment) -> GeneratedFactsStore {
        let file = environment[fileVariable].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
        return GeneratedFactsStore(root: ReleaseLayout.fromEnvironment().root, file: file)
    }

    /// Whether the command line (without the program name) runs a command that needs the gathered facts:
    /// any command but ``commandsWithoutFacts``; never a help or version request, which must work in any
    /// checkout.
    static func needsFacts(arguments: [String]) -> Bool {
        guard let command = arguments.first, !command.hasPrefix("-") else {
            return false
        }
        return !commandsWithoutFacts.contains(command) && !HelpRequest.isTyped(in: arguments)
    }

    /// Stops a command a Swift package cannot serve, with `SwiftPackageGuard`'s one line, exit 1; the
    /// repository's kind is read from disk (`ProjectKind.detect(root:fileManager:)`), so the line comes
    /// before any fact is required, even when `build/armador.json` is missing. A help or version request
    /// always passes.
    static func guardSwiftPackage(arguments: [String]) throws {
        guard let command = arguments.first, !command.hasPrefix("-") else {
            return
        }
        guard !HelpRequest.isTyped(in: arguments) else {
            return
        }
        try stopUnlessServed(command: command)
    }

    /// Stops `command` with `SwiftPackageGuard`'s line when the repository is a Swift package and the
    /// command needs an app.
    static func stopUnlessServed(command: String) throws {
        let kind = ProjectKind.detect(root: ReleaseLayout.fromEnvironment().root)
        if let line = SwiftPackageGuard.stopLine(command: command, kind: kind) {
            try CheckFailure.stop([line])
        }
    }

    /// Installs the loader; nothing is read until a command asks for a fact. The loader runs once per
    /// process, so a mise-side change since the facts were gathered is noted once, on stderr; never above
    /// a help, whose default values read the facts too.
    static func install() {
        AppContextStore.install {
            let facts = try store().load { note in
                if !isHelpRequested {
                    ArmadorLog.diagnostics.warning("\(note)")
                }
            }
            return facts.appContext
        }
    }

    /// The gathered facts loaded, else the failure: the lines saying to run `mise run generate` on
    /// stderr, exit 1, no usage text. Under a help request nothing is written: ArgumentParser prints the
    /// help in place of the failure.
    @discardableResult
    static func require() throws -> AppContext {
        do {
            return try AppContextStore.require()
        } catch let error as GeneratedFactsError {
            guard !isHelpRequested else {
                throw ExitCode.failure
            }
            try CheckFailure.stop(error.lines)
        }
    }

    /// Where the app's Tuist manifests sit under `root`: the Tuist folder and the projects the facts
    /// record, and the `Tuist/` folder found from the Tuist folder upward.
    static func manifestPaths(root: URL) throws -> TuistManifestPaths {
        let facts = try facts()
        return TuistManifestPaths(facts: facts,
                                  tuistFolder: TuistFolder.helpersFolder(root: root, tuistDirectory: facts.tuistDirectory))
    }

    /// The gathered facts themselves (schemes, targets), for a command that needs more than the context.
    static func facts() throws -> GatheredFacts {
        try require()
        do {
            return try store().load()
        } catch {
            try CheckFailure.stop(error.lines)
        }
    }
}
