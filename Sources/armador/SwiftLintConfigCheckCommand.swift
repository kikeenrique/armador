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
/// verifies the SwiftLint config without linting a source, and `SwiftFormatConfigCheck`, which holds the
/// app's `.swift-format` to the shared one (specs/build-and-commands.md § Style, docs, housekeeping).
///
/// The format file is judged here, not by a command of its own, so that every app's `code-style-check`,
/// which already runs this one, catches it.
struct SwiftLintConfigCheckCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "swiftlint-config-check",
        abstract: "Verify the SwiftLint config is valid, its rules active, and that it and .swift-format keep the shared set."
    )

    @Argument(help: "The SwiftLint configuration file, relative to the repo root.")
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

    /// Every rule's options as SwiftLint applies them with the config at `path`.
    private static func resolvedOptions(configPath: String) async throws -> SwiftLintResolvedConfig {
        try await SwiftLintResolvedConfig(output: Shell.run("swiftlint",
                                                            ["rules", "--config", configPath, "--config-only"],
                                                            echo: false,
                                                            stream: false,
                                                            mergeStandardError: false))
    }

    /// The shared file `name` in the support bundle beside this binary: the one `support-write` copies
    /// to `.armador/`, where `support-check` holds the app's copy to it.
    private static func sharedFile(_ name: String) throws -> URL {
        try SupportCommandContext.supportDirectory().appendingPathComponent(name)
    }

    /// `<command> failed: <its trimmed output>`.
    private static func describe(_ error: CommandError) -> String {
        let output = error.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(error.executable) \(error.arguments.joined(separator: " ")) failed: \(output)"
    }

    /// Prints the failure block raw on stderr and returns exit 1 to throw.
    private static func fail(_ configURL: URL, _ errors: [String]) -> ExitCode {
        let lines = SwiftLintConfigCheck.failureLines(configPath: configURL.path, errors: errors)
        ArmadorLogStream.write(.standardError, lines.joined(separator: "\n") + "\n")
        return ExitCode(1)
    }

    /// The app's own source files, by the gathered facts and git.
    private static func sourcePaths(root: URL) async throws -> SourcePathCheck {
        let facts = try FactsAccess.facts()
        let nested = facts.package == nil
            ? try NestedPackages.folders(root: root, tuistFolder: FactsAccess.manifestPaths(root: root).tuistFolderPath)
            : []
        let output = try await Shell.run("git",
                                         SourcePathCheck.gitArguments,
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false)
        return SourcePathCheck(sourceFolders: SourcePathCheck.sourceFolders(facts: facts, nestedPackages: nested),
                               swiftFiles: MarkdownSpanCheckFiles.tracked(gitOutput: output))
    }

    /// The differences of the app's root `.swift-format` from the shared one, none without the file.
    private static func formatDifferences(root: URL, paths: SourcePathCheck) async throws -> SharedSettingsReport {
        let name = CodeStyleFixInvocation.appSwiftFormatConfiguration
        let url = root.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return SharedSettingsReport()
        }
        let options = try await Shell.run("swiftformat", ["--options"], echo: false, stream: false)
        return try SwiftFormatConfigCheck.differences(
            contents: String(contentsOf: url, encoding: .utf8),
            configName: name,
            shared: String(contentsOf: sharedFile(SupportFiles.swiftFormatFileName), encoding: .utf8),
            formattingOptions: SwiftFormatConfigCheck.formattingOptions(in: options),
            paths: paths
        )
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
        let shared: SwiftLintConfigFile
        let sharedPath: String
        do {
            let url = try Self.sharedFile(SupportFiles.swiftlintFileName)
            sharedPath = url.path
            shared = try SwiftLintConfigFile(contents: String(contentsOf: url, encoding: .utf8))
        } catch {
            throw Self.fail(configURL, errors + ["cannot read the shared lint rules armador ships: \(error)"])
        }
        let namesSharedParent = SwiftLintConfigCheck.namesSharedParent(parentConfig: file.parentConfig,
                                                                       configURL: configURL,
                                                                       root: root)
        var differences = SharedSettingsReport()
        let enabledRules: [String]
        let sharedOptInRules: [String]
        do {
            let sharedEnabledRules = try await Set(
                SwiftLintRuleTable.identifiers(in: Self.enabledRulesOutput(configPath: sharedPath))
            )
            let sharedErrors = SwiftLintConfigCheck.sharedRuleErrors(config: file,
                                                                     shared: shared,
                                                                     sharedEnabledRules: sharedEnabledRules,
                                                                     namesSharedParent: namesSharedParent)
            errors += sharedErrors
            // A config that drops shared rules is already told which key does it, so its dormant list and
            // its count hold only the rules it lists itself.
            sharedOptInRules = sharedErrors.isEmpty ? SwiftLintConfigCheck.configuredOptInRules(config: shared) : []

            let knownRules = try await Self.knownRules()
            let validRules = SwiftLintConfigCheck.validRules(known: knownRules,
                                                             config: file,
                                                             sharedRuleIds: shared.customRuleIds)
            errors += SwiftLintConfigCheck.unknownRuleErrors(config: file, validRules: validRules)
            let enabledOutput = try await Self.enabledRulesOutput(configPath: configURL.path)
            errors += SwiftLintConfigCheck.warningErrors(enabledOutput: enabledOutput)
            enabledRules = SwiftLintRuleTable.identifiers(in: enabledOutput)
            errors += SwiftLintConfigCheck.dormantOptInErrors(config: file,
                                                              sharedOptInRules: sharedOptInRules,
                                                              validRules: validRules,
                                                              enabledRules: enabledRules)

            let paths = try await Self.sourcePaths(root: root)
            differences.append(paths.report(configName: configURL.lastPathComponent,
                                            folder: SwiftLintConfigCheck.folder(of: configURL, root: root),
                                            included: file.pathLists["included", default: []],
                                            excluded: file.pathLists["excluded", default: []]))
            // Without the shared parent every shared option differs, and the parent error already says why.
            if namesSharedParent {
                try await differences.append(SwiftLintConfigCheck.differences(
                    config: file,
                    configName: configURL.lastPathComponent,
                    resolved: Self.resolvedOptions(configPath: configURL.path),
                    shared: SwiftLintSharedSet(config: shared,
                                               resolved: Self.resolvedOptions(configPath: sharedPath),
                                               enabledRules: sharedEnabledRules),
                    knownRules: Set(knownRules)
                ))
            }
            try await differences.append(Self.formatDifferences(root: root, paths: paths))
        } catch let error as CommandError {
            throw Self.fail(configURL, errors + [Self.describe(error)])
        }
        errors += differences.refused

        let task = try? String(contentsOf: root.appendingPathComponent(SwiftLintConfigCheck.taskPath), encoding: .utf8)
        errors += SwiftLintConfigCheck.onlyRuleErrors(taskText: task,
                                                      customRuleIds: SwiftLintConfigCheck.allCustomRuleIds(
                                                          config: file,
                                                          sharedRuleIds: shared.customRuleIds
                                                      ),
                                                      configName: configURL.lastPathComponent)
        let allowed = SwiftLintConfigCheck.differenceLines(differences.allowed)
        if !allowed.isEmpty {
            ArmadorLog.output.info("\(allowed.joined(separator: "\n"))")
        }
        guard errors.isEmpty else {
            throw Self.fail(configURL, errors)
        }
        let optInCount = SwiftLintConfigCheck.configuredOptInRules(config: file, sharedOptInRules: sharedOptInRules).count
        let pass = SwiftLintConfigCheck.passLines(configPath: configURL.path,
                                                  enabledRules: enabledRules.count,
                                                  configuredOptInRules: optInCount)
        ArmadorLog.output.info("\(pass.joined(separator: "\n"))")
    }
}
