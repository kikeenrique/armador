//
//  CheckTestPlansCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador check-test-plans` — the I/O around ArmadorCore's `TestPlanCheck`: reads the app
/// repository's test plans, its modules folder, its `TestParts.json` and its Tuist manifests, and
/// fails on any broken rule (specs/build-and-commands.md § Tests).
struct CheckTestPlansCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "check-test-plans",
        abstract: "Verify the test plans cover every test target once, carry their tuning, and that nothing skips a test by name."
    )

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root
        let paths = try FactsAccess.manifestPaths(root: root)
        let facts = try FactsAccess.facts()
        let located = TestPlanLocation.paths(facts: facts)
        let planPaths = Dictionary(uniqueKeysWithValues: TestPlanCheck.planNames.map {
            ($0, TestPlanLocation.path(of: $0, located: located, paths: paths))
        })
        let planTexts = try plans(root: root, planPaths: planPaths)
        let moduleFolders = try modules(root: root)
        // Only the Contract coverage rule reads the test sources, and it runs only beside a Contract plan.
        var sources: [String: [String: String]] = [:]
        if planTexts[TestPlanCheck.contractPlanName] != nil {
            sources = try testSources(root: root, modules: moduleFolders)
        }
        let check = try TestPlanCheck(plans: planTexts,
                                      modules: moduleFolders,
                                      partsFile: try? String(contentsOf: root.appendingPathComponent(TestPlanCheck.partsFileName),
                                                             encoding: .utf8),
                                      manifests: manifests(root: root, paths: paths),
                                      projectName: AppIdentity.projectName,
                                      planPaths: planPaths,
                                      containers: TestPlanLocation.containers(facts: facts),
                                      testSources: sources,
                                      unknownPlans: unknownPlans(root: root, located: located, paths: paths))
        let problems = check.problems
        guard problems.isEmpty else {
            for problem in problems {
                ArmadorLog.diagnostics.error("✗ \(problem)")
            }
            throw ExitCode(1)
        }
        let partsFile = check.partsFile == nil ? "no \(TestPlanCheck.partsFileName)" : "\(TestPlanCheck.partsFileName) valid"
        ArmadorLog.output.info(
            "✓ test plans: \(check.plans.count) plans and \(check.manifests.count) manifests checked; \(partsFile)"
        )
    }

    /// Each plan of `planPaths` that exists, by name: where a generated scheme places it, else in the
    /// Tuist folder (``TestPlanLocation``).
    private func plans(root: URL, planPaths: [String: String]) throws -> [String: String] {
        var plans: [String: String] = [:]
        for (name, path) in planPaths {
            let url = root.appendingPathComponent(path)
            if FileManager.default.fileExists(atPath: url.path) {
                plans[name] = try String(contentsOf: url, encoding: .utf8)
            }
        }
        return plans
    }

    /// Each existing plan under a name the check has no rule for, where `test-matrix` finds plans: the ones
    /// a generated scheme names and the ones in the Tuist folder.
    private func unknownPlans(root: URL, located: [String: String], paths: TuistManifestPaths) throws -> [String] {
        let folder = WorkspaceLocation.directoryURL(in: root, directory: paths.tuistDirectory)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        return TestPlanLocation
            .unknownPlans(located: located, folderFiles: files, tuistDirectory: paths.tuistDirectory)
            .filter { FileManager.default.fileExists(atPath: root.appendingPathComponent($0).path) }
    }

    /// Each directory under the modules folder (from the gathered facts, `Projects` by default), with the names of
    /// the directories it holds; none when the folder is missing, which the check then reports as a
    /// repository with no module.
    private func modules(root: URL) throws -> [String: Set<String>] {
        try TestTreeFiles.folders(in: root.appendingPathComponent(ModulesLocation.directory)) ?? [:]
    }

    /// Each test target's Swift files, by the `<Module><Kind>` name the folder convention gives it, then by
    /// repository-relative path: every `.swift` file under each module's test-kind folders.
    private func testSources(root: URL, modules: [String: Set<String>]) throws -> [String: [String: String]] {
        var sources: [String: [String: String]] = [:]
        for (module, folders) in modules where TestTreeFiles.isModule(folders: folders) {
            for kind in TestKind.allCases where folders.contains(kind.directory) {
                let folder = "\(ModulesLocation.directory)/\(module)/\(kind.directory)"
                sources["\(module)\(kind.directory)"] = try TestTreeFiles.swiftFiles(under: folder, of: root)
            }
        }
        return sources
    }

    /// Each project's `Project.swift`, `Tuist.swift` and every Swift file under the helpers folder, where
    /// the gathered facts place them (``TuistManifestPaths/schemeManifestCandidates``), that exists, by
    /// repository-relative path.
    private func manifests(root: URL, paths: TuistManifestPaths) throws -> [String: String] {
        var files = try TestTreeFiles.swiftFiles(under: paths.helpersFolder, of: root)
        for path in paths.schemeManifestCandidates {
            let url = root.appendingPathComponent(path)
            if FileManager.default.fileExists(atPath: url.path) {
                files[path] = try String(contentsOf: url, encoding: .utf8)
            }
        }
        return files
    }
}
