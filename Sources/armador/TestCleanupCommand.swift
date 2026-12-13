//
//  TestCleanupCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador test-cleanup` — ends what a test step of this checkout left running: the `xcodebuild` /
/// `tuist` that names its workspace, and the app and UI-test runner started from its build products.
///
/// A CI runner that times out or cancels a step signals only the step's top shell, so the test
/// session below it keeps running and the next job on the runner starts underneath it. CI therefore
/// kills nothing, and this is the owner's hand-run tool after a manual cancel, in no lane. The selection
/// is ArmadorCore's (`LeftoverTestProcessPlan`); this lists the processes, finds the checkout's
/// DerivedData folders, signals and reports (specs/build-and-commands.md § Tests).
struct TestCleanupCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-cleanup",
        abstract: "End the test processes this checkout left running (xcodebuild/tuist, its app, its UI-test runner).",
        discussion: """
        Sends SIGTERM, waits up to 5 s, then SIGKILLs what is left. Touches nothing outside this \
        checkout. Exits 0 once it has run, whatever it found or ended; 1 only when the process list \
        cannot be read.
        """
    )

    /// How long the processes get to exit on SIGTERM before SIGKILL.
    private static let graceSeconds = 5.0

    @Flag(help: "List what would be ended; signal nothing.")
    var dryRun = false

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root.standardizedFileURL.path
        let workspace = (root as NSString).appendingPathComponent(WorkspaceLocation.workspacePath())
        let products = productsDirectories(for: workspace)
        ArmadorLog.diagnostics.info("▶ test-cleanup: workspace \(workspace)")
        if products.isEmpty {
            ArmadorLog.diagnostics.info("▶ test-cleanup: no DerivedData folder names this workspace — matching by arguments only")
        } else {
            ArmadorLog.diagnostics.info("▶ test-cleanup: build products \(products.joined(separator: ", "))")
        }

        let table: [ProcessTableEntry]
        do {
            table = try await processTable()
        } catch {
            // Nothing can be selected without the list, so this is the one failure that is not exit 0.
            ArmadorLog.diagnostics.error("✗ test-cleanup: cannot list processes — \(error)")
            throw ExitCode(1)
        }
        let plan = LeftoverTestProcessPlan(table: table,
                                           workspacePath: workspace,
                                           buildDirectory: (root as NSString).appendingPathComponent("build"),
                                           productsDirectories: products,
                                           ownPID: ProcessInfo.processInfo.processIdentifier)
        guard !plan.selected.isEmpty else {
            ArmadorLog.output.info("✓ test-cleanup: nothing left running for this checkout")
            return
        }
        if dryRun {
            for process in plan.selected {
                ArmadorLog.output.info("· would end \(process.summary)")
            }
            return
        }

        await signal("TERM", plan.selected)
        let lingering = await survivors(of: plan.selected, within: Self.graceSeconds)
        if !lingering.isEmpty {
            await signal("KILL", lingering)
        }
        let unkilled = await survivors(of: lingering, within: 1)
        for process in plan.selected {
            if unkilled.contains(process) {
                ArmadorLog.diagnostics.warning("⚠︎ test-cleanup: \(process.summary) is still running after SIGKILL")
            } else if lingering.contains(process) {
                ArmadorLog.output.info("✓ ended \(process.summary) (SIGKILL after \(Int(Self.graceSeconds)) s)")
            } else {
                ArmadorLog.output.info("✓ ended \(process.summary)")
            }
        }
    }

    /// The build-products directories of this workspace's folders in Xcode's default DerivedData; none
    /// when the directory cannot be read.
    private func productsDirectories(for workspace: String) -> [String] {
        let fileManager = FileManager.default
        let derivedData = XcodeDerivedData.defaultDirectory(home: fileManager.homeDirectoryForCurrentUser.path)
        guard let names = try? fileManager.contentsOfDirectory(atPath: derivedData) else {
            return []
        }
        var infoPlists: [String: Data] = [:]
        for name in names where XcodeDerivedData.isCandidateFolder(name) {
            let folder = (derivedData as NSString).appendingPathComponent(name)
            if let data = fileManager.contents(atPath: (folder as NSString).appendingPathComponent("info.plist")) {
                infoPlists[folder] = data
            }
        }
        return XcodeDerivedData.productsDirectories(for: workspace, infoPlists: infoPlists)
    }

    /// Every process on the machine, as `ps` lists it.
    private func processTable() async throws -> [ProcessTableEntry] {
        let output = try await Shell.run(
            "ps",
            ProcessTableEntry.psArguments,
            echo: false,
            stream: false,
            mergeStandardError: false
        )
        return ProcessTableEntry.parse(output)
    }

    /// Sends `SIG<name>` to every process of `processes`. A process that has already exited makes
    /// `kill` fail, which is the outcome wanted, so the failure is not reported here; whoever is still
    /// running shows up in the next listing.
    private func signal(_ name: String, _ processes: [LeftoverTestProcess]) async {
        let pids = processes.map { String($0.entry.pid) }
        _ = try? await Shell.run("kill", ["-\(name)"] + pids, echo: false, stream: false)
    }

    /// The processes of `processes` still running after up to `seconds`, listed every quarter second
    /// until none is left.
    private func survivors(of processes: [LeftoverTestProcess], within seconds: Double) async -> [LeftoverTestProcess] {
        var remaining = processes
        let deadline = Date().addingTimeInterval(seconds)
        while !remaining.isEmpty, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(250))
            guard let table = try? await processTable() else {
                break
            }
            remaining = LeftoverTestProcessPlan.survivors(of: remaining, in: table)
        }
        return remaining
    }
}
