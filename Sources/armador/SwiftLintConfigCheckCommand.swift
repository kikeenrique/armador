//
//  SwiftLintConfigCheckCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador swiftlint-config-check [config]` — verify the SwiftLint configuration (default
//  `.swiftlint.yml`) without linting any source: it is structurally valid, names no rule SwiftLint does
//  not know, makes SwiftLint emit no config warning, enables every opt-in rule it lists, and its
//  `custom_rules` keys match `code-style-check`'s `--only-rule` lines. The checks are ArmadorCore
//  (`SwiftLintConfigFile`, `SwiftLintRuleTable`, `SwiftLintConfigCheck`); this command moves to the
//  repo root, runs `swiftlint rules` twice and prints.
//
//  The list of every known rule is read in an empty temporary directory, so no configuration there
//  colours it. A failure prints, raw on stderr, `SwiftLint config check failed for <path>:` and one
//  `- <error>` line per problem, and exits 1; a pass prints two timestamped status lines.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct SwiftLintConfigCheckCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "swiftlint-config-check",
        abstract: "Verify the SwiftLint config is structurally valid and all configured rules are active."
    )

    @Argument(help: "The configuration file, relative to the repo root.")
    var config: String = ".swiftlint.yml"

    /// Every rule SwiftLint knows, from `swiftlint rules` run in an empty temporary directory; the
    /// working directory is restored afterwards.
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
        let validRules: Set<String>
        let enabledOutput: String
        do {
            validRules = try await SwiftLintConfigCheck.validRules(known: Self.knownRules(), config: file)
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
                                                      customRuleIds: file.customRuleIds,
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
