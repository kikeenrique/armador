//
//  GenerateCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador generate` — the steps `GeneratePlan` decides from the flags, each done as it comes: the package
//  checkouts and the Tuist floor checked, the app's name dumped and its signing team resolved for the
//  `tuist` launches that follow (`TuistTeam`), the install, warm and generate phases, then the facts armador
//  needs gathered from `tuist dump`, the generated `.xcscheme` files and `mise tasks ls` into
//  `build/armador.json` (`GatheredFacts`, `GenerateInvocation`).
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
        """,
        discussion: """
        With no phase flag: tuist install when Tuist/Package.swift exists, tuist generate, the facts; the \
        binary cache is not warmed. --install, --warm and --generate run only the phases given, always in \
        that order, and the facts are gathered only after a generate. All three together repair a \
        checkout. Exits 1 before any phase when a package checkout links to a folder that no longer \
        exists, deleting nothing; a failing tuist step exits with tuist's own code.
        """
    )

    @Flag(name: .long, help: "Run the install phase: tuist install, when Tuist/Package.swift exists.")
    var install = false

    @Flag(name: .long, help: """
    Run the warm phase: tuist cache warm (needs DEVELOPER_DIR, the pinned Xcode). Without --generate, a \
    generate is needed before any test run.
    """)
    var warm = false

    @Flag(name: .long, help: "Run the generate phase: tuist generate --no-open, then gather the facts.")
    var generate = false

    @Option(name: .long, help: ArgumentHelp("""
    The cache profile of the warm and the generate, passed to Tuist as typed: only-external, all-possible, \
    none, or one of the app's own (default: only-external when warming, else the app's or Tuist's default).
    """, valueName: "name"))
    var cacheProfile: String?

    @Flag(name: .long, help: """
    Run no install, warm or generate; gather the facts again from the workspace on disk.
    """)
    var gatherOnly = false

    @Option(name: .long, help: "Write the facts to this file instead of build/armador.json.")
    var output: String?

    @Option(name: .long, help: "The repository to gather from (default: the project root).")
    var root: String?

    @Option(name: .long, help: """
    The folder holding the Tuist manifests, relative to the root or absolute, inside the repository \
    (default: the root, else the one folder one level down holding a Workspace.swift or Project.swift).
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

    func validate() throws {
        _ = try plan()
    }

    /// The manifests' folder `--workspace-dir` names, from the repository root, empty for the root itself;
    /// nil when it is not typed. A folder outside the repository is refused: the facts record it from the
    /// root, for every command to read.
    func typedTuistDirectory(root: URL) throws -> String? {
        try workspaceDir.map { typed in
            guard let folder = RepositoryPath.fromRoot(typed, root: root) else {
                throw ValidationError("--workspace-dir (\(typed)) must be a folder inside the repository")
            }
            return TuistPathDump.normalised(folder) ?? ""
        }
    }

    func run() async throws {
        let plan = try plan()
        let root = root.map { URL(fileURLWithPath: $0).standardizedFileURL } ?? ReleaseLayout.fromEnvironment().root
        if workspaceDir == nil, ProjectKind.detect(root: root) == .swiftPackage {
            if let line = plan.packageStopLine {
                try CheckFailure.stop([line])
            }
            try await generatePackage(root: root)
            return
        }
        let tuistDirectory: String
        if let typed = try typedTuistDirectory(root: root) {
            tuistDirectory = typed
        } else {
            do {
                tuistDirectory = try TuistFolder.locate(root: root)
            } catch {
                try CheckFailure.stop([error.message])
            }
        }
        let tuistURL = WorkspaceLocation.directoryURL(in: root, directory: tuistDirectory)
        let steps = plan.steps(tuistDirectory: tuistURL.path,
                               declaresPackages: GenerateInvocation.needsInstall(root: root, tuistDirectory: tuistDirectory))
        do {
            try await perform(steps, root: root, tuistDirectory: tuistDirectory, tuistURL: tuistURL)
            if let line = plan.closingLine {
                ArmadorLog.output.info("\(line)")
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

    /// The run the typed flags ask for, a refused combination as a usage error.
    private func plan() throws -> GeneratePlan {
        let typed: [(phase: GeneratePhase, isOn: Bool)] = [(.install, install), (.warm, warm), (.generate, generate)]
        do {
            return try GeneratePlan(selected: Set(typed.filter(\.isOn).map(\.phase)),
                                    profile: cacheProfile,
                                    gatherOnly: gatherOnly,
                                    hasOutput: output != nil)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// Does each step of the plan in turn; the first that fails ends the run.
    private func perform(_ steps: [GeneratePlan.Step], root: URL, tuistDirectory: String, tuistURL: URL) async throws {
        // The variables of the pinned Xcode alone, never the whole environment: what a launch is given wins
        // over the resolved team, so a blank `TUIST_DEVELOPMENT_TEAM` in it would drop the team.
        var xcodeVariables: [String: String] = [:]
        for step in steps {
            switch step {
            case .checkLinks:
                let lines = TuistCheckoutLinks.stopLines(root: root, tuistDirectory: tuistDirectory)
                if !lines.isEmpty {
                    try CheckFailure.stop(lines)
                }
            case .requirePinnedXcode:
                xcodeVariables = try ToolchainEnvironment.resolve().developerDirectory.environmentOverride
            case .checkTuistVersion:
                let tuistVersion = await MachineCommand.tuistVersion()
                guard let tuistVersion, TuistVersionFloor.isSupported(tuistVersion) else {
                    try CheckFailure.stop(TuistVersionFloor.stopLines(found: tuistVersion))
                }
            case .resolveTeam:
                // `build/armador.json` may not exist yet, so the name `[app.<name>]` is looked up under
                // comes from a dump run before the team is known; the name does not depend on it.
                try await TuistTeam.install(app: Self.appName(tuistURL: tuistURL))
            case let .tuist(arguments):
                try await Shell.run("tuist", arguments, environment: xcodeVariables)
            case .reportNothingToInstall:
                ArmadorLog.output.info("\(GeneratePlan.nothingToInstallLine)")
            case .gatherFacts:
                try await writeFacts(root: root, tuistDirectory: tuistDirectory, tuistURL: tuistURL)
            }
        }
    }

    /// Gathers the app's facts, writes them and names the default scheme.
    private func writeFacts(root: URL, tuistDirectory: String, tuistURL: URL) async throws {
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
