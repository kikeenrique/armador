//
//  DocsCommand+Check.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador docs --check`: each module doc-built in turn with warnings as errors
//  (`DocsCheckInvocation`) and judged by `DocsCheckVerdict`; a failure exits 1 only after every module
//  has been judged.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension DocsCommand {
    /// Checks `moduleFilter`, or every catalog's module, in an app: its own modules through the
    /// workspace, then those of the Swift packages nested in its repository through each package
    /// (``DocsCheckPlan``).
    func check(moduleFilter: String?, root: URL, environment: [String: String]) async throws {
        let plan = try await DocsCheckPlan(
            moduleFilter: moduleFilter,
            catalogModules: DocsCatalogs.moduleNames(catalogPaths: DocsCatalogs.catalogPaths(root: root)),
            nested: nestedPackages(root: root, environment: environment)
        )
        try Self.remove(DocsCheckInvocation.buildDirectory)

        var failed: [String] = []
        for module in plan.appModules {
            let (log, status) = try await docbuild(module: module, environment: environment)
            if report(DocsCheckVerdict(module: module, log: log, exitStatus: status), module: module) {
                failed.append(module)
            }
        }
        for package in plan.packages {
            failed += try await check(package, root: root, environment: environment)
        }

        guard failed.isEmpty else {
            ArmadorLog.output.info("\(DocsCheckInvocation.failureLine(failed: failed))")
            throw ExitCode(1)
        }
        ArmadorLog.output.info("\(DocsCheckInvocation.passLine(modules: plan.moduleNames))")
    }

    /// Prints `verdict` under `module`'s status line; whether the module failed.
    func report(_ verdict: DocsCheckVerdict, module: String) -> Bool {
        ArmadorLog.output.info("\(verdict.statusLine(module: module))")
        for line in verdict.detailLines {
            print(line)
        }
        return verdict.failed
    }

    /// Checks a Swift package: `moduleFilter`, or every target with a catalog, each doc-built through its
    /// scheme at the package's root (`DocsPackageModules`) and judged on its own folder. The targets
    /// without a catalog are named, and the verdict is the app's: a failure exits 1 only after every
    /// module has been judged.
    func checkPackage(moduleFilter: String?, root: URL, environment: [String: String]) async throws {
        guard let package = try FactsAccess.facts().package else {
            try CheckFailure.stop([SwiftPackageGuard.line(command: "docs")])
        }
        let all = DocsPackageModules.modules(package: package,
                                             catalogPaths: DocsPackageModules.catalogPaths(root: root, package: package))
        let modules = DocsPackageModules.judged(all, moduleFilter: moduleFilter)
        if let moduleFilter, modules.isEmpty {
            try CheckFailure.stop([DocsPackageModules.unknownModuleLine(moduleFilter)])
        }
        if moduleFilter == nil, let line = DocsPackageModules.uncataloguedLine(all) {
            ArmadorLog.output.info("\(line)")
        }
        try Self.remove(DocsCheckInvocation.buildDirectory)

        var failed: [String] = []
        for module in modules {
            let arguments = DocsCheckInvocation.packageXcodebuildArguments(scheme: module.scheme)
            let (log, status) = try await docbuild(arguments: arguments, environment: environment)
            if report(DocsCheckVerdict(folder: module.folder, log: log, exitStatus: status), module: module.name) {
                failed.append(module.name)
            }
        }

        guard failed.isEmpty else {
            ArmadorLog.output.info("\(DocsCheckInvocation.failureLine(failed: failed))")
            throw ExitCode(1)
        }
        ArmadorLog.output.info("\(DocsCheckInvocation.passLine(modules: modules.map(\.name)))")
    }

    /// One module's docbuild: its combined output and exit status. A program that cannot be launched
    /// counts as its exit status (127 / 126), like any other failed build.
    func docbuild(module: String, environment: [String: String]) async throws -> (log: String, status: Int32) {
        try await docbuild(arguments: DocsCheckInvocation.xcodebuildArguments(module: module), environment: environment)
    }

    /// One docbuild with `arguments`: its combined output and exit status.
    func docbuild(arguments: [String], environment: [String: String]) async throws -> (log: String, status: Int32) {
        do {
            let log = try await Shell.run("xcodebuild",
                                          arguments,
                                          environment: environment,
                                          stream: false)
            return (log, 0)
        } catch let error as CommandError {
            return (error.output, error.exitCode)
        }
    }
}
