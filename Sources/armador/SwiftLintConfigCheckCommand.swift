//
//  SwiftLintConfigCheckCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador swiftlint-config-check` — the I/O around ArmadorCore's `SwiftLintConfigCheck`, which
/// verifies the SwiftLint config without linting a source (specs/build-and-commands.md § Style, docs,
/// housekeeping).
struct SwiftLintConfigCheckCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "swiftlint-config-check",
        abstract: "Verify the SwiftLint config is structurally valid and all configured rules are active."
    )

    @Argument(help: "The configuration file, relative to the repo root.")
    var config: String = ".swiftlint.yml"

    /// Every rule SwiftLint knows, from `swiftlint rules` run in an empty temporary directory so no
    /// configuration colours it; the working directory is restored afterwards.
    private static func knownRules() async throws -> [String] {
        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory
            .appendingPathComponent("swiftlint-config-check-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let previous = fileManager.currentDirectoryPath
        defer {
            _ = fileManager.changeCurrentDirectoryPath(previous)
            try? fileManager.removeItem(at: directory)
        }
        _ = fileManager.changeCurrentDirectoryPath(directory.path)
        let output = try await Shell.run("swiftlint", ["rules"], echo: false, stream: false)
        return SwiftLintRuleTable.identifiers(in: output)
    }

    /// The rules the config at `path` enables, as `swiftlint rules --config <path> --enabled` prints them.
    private static func enabledRulesOutput(configPath: String) async throws -> String {
        try await Shell.run("swiftlint", ["rules", "--config", configPath, "--enabled"], echo: false, stream: false)
    }

    /// The ids of the shared custom rules, parsed from the lint file in the support bundle beside this
    /// binary: the one `support-write` copies to `.armador/swiftlint.yml`, where `support-check` holds
    /// the app's copy to it.
    private static func sharedRuleIds() throws -> [String] {
        let url = try SupportCommandContext.supportDirectory().appendingPathComponent(SupportFiles.swiftlintFileName)
        return try SwiftLintConfigFile(contents: String(contentsOf: url, encoding: .utf8)).customRuleIds
    }

    /// `swiftlint <arguments> failed: <its trimmed output>`.
    private static func describe(_ error: CommandError) -> String {
        let output = error.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return "swiftlint \(error.arguments.joined(separator: " ")) failed: \(output)"
    }

    /// Prints the failure block raw on stderr and returns exit 1 to throw.
    private static func fail(_ configURL: URL, _ errors: [String]) -> ExitCode {
        let lines = SwiftLintConfigCheck.failureLines(configPath: configURL.path, errors: errors)
        FileHandle.standardError.write(Data((lines.joined(separator: "\n") + "\n").utf8))
        return ExitCode(1)
    }

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ swiftlint-config-check: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let configURL = URL(fileURLWithPath: config, relativeTo: root).standardizedFileURL
        let contents: String
        do {
            contents = try String(contentsOf: configURL, encoding: .utf8)
        } catch {
            throw Self.fail(configURL, ["cannot read config: \(error.localizedDescription)"])
        }

        let file = SwiftLintConfigFile(contents: contents)
        var errors = file.errors
        let sharedRuleIds: [String]
        do {
            sharedRuleIds = try Self.sharedRuleIds()
        } catch {
            throw Self.fail(configURL, errors + ["cannot read the shared lint rules armador ships: \(error)"])
        }
        errors += SwiftLintConfigCheck.sharedRuleErrors(
            config: file,
            sharedRuleIds: sharedRuleIds,
            namesSharedParent: SwiftLintConfigCheck.namesSharedParent(parentConfig: file.parentConfig,
                                                                      configURL: configURL,
                                                                      root: root)
        )
        let validRules: Set<String>
        let enabledOutput: String
        do {
            validRules = try await SwiftLintConfigCheck.validRules(known: Self.knownRules(),
                                                                   config: file,
                                                                   sharedRuleIds: sharedRuleIds)
        } catch let error as CommandError {
            throw Self.fail(configURL, errors + [Self.describe(error)])
        }
        errors += SwiftLintConfigCheck.unknownRuleErrors(config: file, validRules: validRules)
        do {
            enabledOutput = try await Self.enabledRulesOutput(configPath: configURL.path)
        } catch let error as CommandError {
            throw Self.fail(configURL, errors + [Self.describe(error)])
        }
        errors += SwiftLintConfigCheck.warningErrors(enabledOutput: enabledOutput)
        let enabledRules = SwiftLintRuleTable.identifiers(in: enabledOutput)
        errors += SwiftLintConfigCheck.dormantOptInErrors(config: file, validRules: validRules, enabledRules: enabledRules)

        let task = try? String(contentsOf: root.appendingPathComponent(SwiftLintConfigCheck.taskPath), encoding: .utf8)
        errors += SwiftLintConfigCheck.onlyRuleErrors(taskText: task,
                                                      customRuleIds: SwiftLintConfigCheck.allCustomRuleIds(
                                                          config: file,
                                                          sharedRuleIds: sharedRuleIds
                                                      ),
                                                      configName: configURL.lastPathComponent)
        guard errors.isEmpty else {
            throw Self.fail(configURL, errors)
        }
        let optInCount = SwiftLintConfigCheck.configuredOptInRules(config: file).count
        let pass = SwiftLintConfigCheck.passLines(configPath: configURL.path,
                                                  enabledRules: enabledRules.count,
                                                  configuredOptInRules: optInCount)
        ArmadorLog.output.info("\(pass.joined(separator: "\n"))")
    }
}
