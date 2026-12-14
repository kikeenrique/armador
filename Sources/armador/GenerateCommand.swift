//
//  GenerateCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador generate` — the Tuist floor checked, the app's name dumped and its signing team resolved for
//  the `tuist` launches that follow (`TuistTeam`), `tuist install` when `Tuist/Package.swift` exists,
//  `tuist generate --no-open`, then the facts armador needs gathered from `tuist dump`, the generated
//  `.xcscheme` files and `mise tasks ls` into `build/armador.json` (`GatheredFacts`, `GenerateInvocation`).
//  A Swift package (`ProjectKind`) runs no Tuist: `swift package dump-package` and `mise tasks ls` only.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct GenerateCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "generate",
        abstract: """
        Run tuist generate, then gather the app's schemes, targets and tasks into build/armador.json \
        (a Swift package: its targets and tasks, no Tuist).
        """
    )

    @Flag(name: .long, help: "Skip tuist install and tuist generate; gather the facts again from the workspace on disk.")
    var gatherOnly = false

    @Option(name: .long, help: "Write the facts to this file instead of build/armador.json.")
    var output: String?

    @Option(name: .long, help: "The repository to gather from (default: the project root).")
    var root: String?

    @Option(name: .long, help: """
    The folder holding the Tuist manifests, relative to the root (default: the root, else the one folder \
    one level down holding a Workspace.swift or Project.swift).
    """)
    var workspaceDir: String?

    /// The repository's mise tasks and the files that define them, repository-relative.
    private static func taskListing(root: URL) async throws -> (tasks: MiseTaskList, files: [String]) {
        let listing = try await Shell.run("mise",
                                          GenerateInvocation.taskListArguments(root: root.path),
                                          stream: false,
                                          mergeStandardError: false)
        let tasks = try MiseTaskList(json: Data(listing.utf8))
        // mise prints real paths; a root reached through a symbolic link would otherwise match none.
        let files = GatheredFacts.repositoryRelative(tasks.definingFiles, root: root.resolvingSymlinksInPath().path)
            + GatheredFacts.repositoryRelative(tasks.definingFiles, root: root.path)
        return (tasks, files)
    }

    /// The app's name as the manifests in `tuistURL` give it: the workspace's when `Workspace.swift`
    /// exists, else the project's (``GatheredFacts/workspaceContainerName(workspace:firstProject:)``).
    private static func appName(tuistURL: URL) async throws -> String {
        let decoder = JSONDecoder()
        if FileManager.default.fileExists(atPath: tuistURL.appendingPathComponent("Workspace.swift").path) {
            let workspace = try await decoder.decode(TuistWorkspaceDump.self,
                                                     from: dump(.workspace, directory: tuistURL.path))
            return GatheredFacts.workspaceContainerName(workspace: workspace, firstProject: nil)
        }
        let project = try await decoder.decode(TuistProjectDump.self, from: dump(.project, directory: tuistURL.path))
        return GatheredFacts.workspaceContainerName(workspace: nil, firstProject: project)
    }

    private static func dump(_ manifest: GenerateInvocation.Manifest, directory: String) async throws -> Data {
        let json = try await Shell.run("tuist",
                                       GenerateInvocation.dumpArguments(manifest, directory: directory),
                                       stream: false,
                                       mergeStandardError: false)
        return Data(json.utf8)
    }

    func run() async throws {
        let root = root.map { URL(fileURLWithPath: $0).standardizedFileURL } ?? ReleaseLayout.fromEnvironment().root
        if workspaceDir == nil, ProjectKind.detect(root: root) == .swiftPackage {
            try await generatePackage(root: root)
            return
        }
        let tuistDirectory: String
        if let workspaceDir {
            tuistDirectory = TuistPathDump.normalised(workspaceDir) ?? ""
        } else {
            do {
                tuistDirectory = try TuistFolder.locate(root: root)
            } catch {
                try CheckFailure.stop([error.message])
            }
        }
        let tuistURL = WorkspaceLocation.directoryURL(in: root, directory: tuistDirectory)
        let tuistVersion = await MachineCommand.tuistVersion()
        guard let tuistVersion, TuistVersionFloor.isSupported(tuistVersion) else {
            try CheckFailure.stop(TuistVersionFloor.stopLines(found: tuistVersion))
        }
        do {
            // `build/armador.json` may not exist yet, so the name `[app.<name>]` is looked up under comes
            // from a dump run before the team is known; the name does not depend on it.
            try await TuistTeam.install(app: Self.appName(tuistURL: tuistURL))
            if !gatherOnly {
                if GenerateInvocation.needsInstall(root: root, tuistDirectory: tuistDirectory) {
                    try await Shell.run("tuist", GenerateInvocation.installArguments(tuistDirectory: tuistURL.path))
                }
                try await Shell.run("tuist", GenerateInvocation.generateArguments(tuistDirectory: tuistURL.path))
            }
            let facts = try await gather(root: root, tuistDirectory: tuistDirectory, tuistURL: tuistURL)
            let store = GeneratedFactsStore(root: root, file: output.map { URL(fileURLWithPath: $0) })
            try store.write(facts)
            ArmadorLog.output.info("Generated: \(output ?? GeneratedFactsStore.relativePath)")
            if let scheme = facts.defaultSchemeFacts {
                let platforms = scheme.platforms.map(\.rawValue).joined(separator: " ")
                ArmadorLog.output.info("  default scheme \(scheme.name): \(platforms.isEmpty ? "no platform" : platforms)")
            } else {
                ArmadorLog.diagnostics.warning("⚠︎ no scheme is named \(facts.defaultScheme)")
            }
        } catch let error as CommandError {
            let shown = CommandEchoRedaction.redacted(error.arguments).joined(separator: " ")
            ArmadorLog.diagnostics.error("✗ `\(shown)` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        } catch let error as DecodingError {
            ArmadorLog.diagnostics.error("✗ generate: a dump is not in the shape armador reads: \(error)")
            throw ExitCode(1)
        }
    }

    private func gather(root: URL, tuistDirectory: String, tuistURL: URL) async throws -> GatheredFacts {
        let fileManager = FileManager.default
        let decoder = JSONDecoder()
        var workspace: TuistWorkspaceDump?
        var projectDirectories = [tuistDirectory]
        if fileManager.fileExists(atPath: tuistURL.appendingPathComponent("Workspace.swift").path) {
            let dump = try await Self.dump(.workspace, directory: tuistURL.path)
            let decoded = try decoder.decode(TuistWorkspaceDump.self, from: dump)
            workspace = decoded
            projectDirectories = GenerateInvocation.expandProjectDirectories(
                GatheredFacts.projectDirectories(decoded, tuistDirectory: tuistDirectory), root: root
            )
        }
        var config: TuistConfigDump?
        if fileManager.fileExists(atPath: tuistURL.appendingPathComponent("Tuist.swift").path) {
            config = try await decoder.decode(TuistConfigDump.self, from: Self.dump(.config, directory: tuistURL.path))
        }
        var projects: [(path: String, dump: TuistProjectDump)] = []
        var projectSchemes: [String: [GatheredScheme]] = [:]
        for directory in projectDirectories {
            let url = WorkspaceLocation.directoryURL(in: root, directory: directory)
            let dump = try await decoder.decode(TuistProjectDump.self, from: Self.dump(.project, directory: url.path))
            projects.append((directory, dump))
            projectSchemes[directory] = GatheredScheme.generated(in: url.appendingPathComponent(dump.name + ".xcodeproj"),
                                                                 containerDirectory: directory)
        }
        let workspaceName = GatheredFacts.workspaceContainerName(workspace: workspace, firstProject: projects.first?.dump)
        let workspaceSchemes = GatheredScheme.generated(in: tuistURL.appendingPathComponent(workspaceName + ".xcworkspace"),
                                                        containerDirectory: tuistDirectory)
        if workspaceSchemes.isEmpty {
            try CheckFailure.stop(GenerateInvocation.missingSchemesLines(tuistDirectory: tuistDirectory,
                                                                         workspaceName: workspaceName))
        }
        let (tasks, taskFiles) = try await Self.taskListing(root: root)
        let inputs = GeneratedFactsStamp.inputPaths(root: root,
                                                    tuistDirectory: tuistDirectory,
                                                    projectDirectories: projectDirectories,
                                                    taskFiles: taskFiles)
        let stamp = GeneratedFactsStamp(contents: GeneratedFactsStamp.contents(of: inputs, root: root),
                                        miseSide: GeneratedFactsStamp.miseSide(taskFiles: taskFiles))
        let tuist = GatheredTuistInputs(tuistDirectory: tuistDirectory,
                                        workspace: workspace,
                                        config: config,
                                        projects: projects,
                                        workspaceSchemes: workspaceSchemes,
                                        projectSchemes: projectSchemes)
        return GatheredFacts.gather(armadorVersion: armadorVersion,
                                    tuist: tuist,
                                    tasks: tasks.names,
                                    taskFiles: Array(Set(taskFiles)).sorted(),
                                    stamp: stamp)
    }

    /// A Swift package's facts: no Tuist runs; `swift package dump-package` gives the name and targets,
    /// `mise tasks ls` the tasks, and the stamp covers `Package.swift`, `Package.resolved`, `mise.toml`
    /// and the task files (``GeneratedFactsStamp/packageInputPaths(root:taskFiles:fileManager:)``).
    private func generatePackage(root: URL) async throws {
        do {
            let json = try await Shell.run("swift",
                                           GenerateInvocation.dumpPackageArguments(root: root.path),
                                           stream: false,
                                           mergeStandardError: false)
            let dump = try JSONDecoder().decode(SwiftPackageDump.self, from: Data(json.utf8))
            let (tasks, taskFiles) = try await Self.taskListing(root: root)
            let inputs = GeneratedFactsStamp.packageInputPaths(root: root, taskFiles: taskFiles)
            let stamp = GeneratedFactsStamp(contents: GeneratedFactsStamp.contents(of: inputs, root: root),
                                            miseSide: GeneratedFactsStamp.miseSide(taskFiles: taskFiles))
            let facts = GatheredFacts.gather(armadorVersion: armadorVersion,
                                             package: dump,
                                             tasks: tasks.names,
                                             taskFiles: Array(Set(taskFiles)).sorted(),
                                             stamp: stamp)
            try GeneratedFactsStore(root: root, file: output.map { URL(fileURLWithPath: $0) }).write(facts)
            ArmadorLog.output.info("Generated: \(output ?? GeneratedFactsStore.relativePath)")
            let targets = facts.package?.targets.map(\.name).joined(separator: " ") ?? ""
            ArmadorLog.output.info("  Swift package \(dump.name): \(targets.isEmpty ? "no target" : targets)")
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ `\(error.executable)` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        } catch let error as DecodingError {
            ArmadorLog.diagnostics.error(
                "✗ generate: `swift package dump-package` is not in the shape armador reads: \(error)"
            )
            throw ExitCode(1)
        }
    }
}
