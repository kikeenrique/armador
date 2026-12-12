//
//  CheckTestPlansCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
        let check = try TestPlanCheck(plans: plans(root: root, paths: paths),
                                      modules: modules(root: root),
                                      partsFile: try? String(contentsOf: root.appendingPathComponent(TestPlanCheck.partsFileName),
                                                             encoding: .utf8),
                                      manifests: manifests(root: root, paths: paths),
                                      projectName: AppIdentity.projectName)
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

    /// Each plan of ``TestPlanCheck/planNames`` in the Tuist folder (the repository root when the
    /// manifests sit there) that exists, by name.
    private func plans(root: URL, paths: TuistManifestPaths) throws -> [String: String] {
        var plans: [String: String] = [:]
        for name in TestPlanCheck.planNames {
            let url = root.appendingPathComponent(paths.testPlan(name))
            if FileManager.default.fileExists(atPath: url.path) {
                plans[name] = try String(contentsOf: url, encoding: .utf8)
            }
        }
        return plans
    }

    /// Each directory under the modules folder (from the gathered facts, `Projects` by default), with the names of
    /// the directories it holds; none when the folder is missing, which the check then reports as a
    /// repository with no module.
    private func modules(root: URL) throws -> [String: Set<String>] {
        try TestTreeFiles.folders(in: root.appendingPathComponent(ModulesLocation.directory)) ?? [:]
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
