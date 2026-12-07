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
        let check = try TestPlanCheck(plans: plans(root: root),
                                      modules: modules(root: root),
                                      partsFile: try? String(contentsOf: root.appendingPathComponent(TestPlanCheck.partsFileName),
                                                             encoding: .utf8),
                                      manifests: manifests(root: root),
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

    /// Each plan of ``TestPlanCheck/planNames`` at the repository root that exists, by name.
    private func plans(root: URL) throws -> [String: String] {
        var plans: [String: String] = [:]
        for name in TestPlanCheck.planNames {
            let url = root.appendingPathComponent("\(name).xctestplan")
            if FileManager.default.fileExists(atPath: url.path) {
                plans[name] = try String(contentsOf: url, encoding: .utf8)
            }
        }
        return plans
    }

    /// Each directory under the modules folder (`MODULES_DIR`, `Projects` by default), with the names of
    /// the directories it holds; none when the folder is missing, which the check then reports as a
    /// repository with no module.
    private func modules(root: URL) throws -> [String: Set<String>] {
        let projects = root.appendingPathComponent(ModulesLocation.directory)
        var modules: [String: Set<String>] = [:]
        guard FileManager.default.fileExists(atPath: projects.path) else {
            return modules
        }
        for name in try directories(in: projects) {
            modules[name] = try Set(directories(in: projects.appendingPathComponent(name)))
        }
        return modules
    }

    /// The names of the directories directly in `directory`, hidden ones left out.
    private func directories(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { name in
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path,
                                                        isDirectory: &isDirectory)
            return !name.hasPrefix(".") && exists && isDirectory.boolValue
        }
    }

    /// `Project.swift`, `Tuist.swift` and every Swift file under `Tuist/ProjectDescriptionHelpers`
    /// that exists, by repository-relative path.
    private func manifests(root: URL) throws -> [String: String] {
        let helpers = "Tuist/ProjectDescriptionHelpers"
        let helperPaths = FileManager.default.enumerator(atPath: root.appendingPathComponent(helpers).path)?
            .compactMap { $0 as? String }
            .filter { $0.hasSuffix(".swift") }
            .map { "\(helpers)/\($0)" } ?? []
        var files: [String: String] = [:]
        for path in ["Project.swift", "Tuist.swift"] + helperPaths {
            let url = root.appendingPathComponent(path)
            if FileManager.default.fileExists(atPath: url.path) {
                files[path] = try String(contentsOf: url, encoding: .utf8)
            }
        }
        return files
    }
}
