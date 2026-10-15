//
//  DocsCommand+Check.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs --check [Module]`: one module, or every module with a catalog, doc-built in turn
//  into a fresh `build/docc-check` with warnings as errors (``DocsCheckInvocation``), each judged
//  from its combined output and exit status (``DocsCheckVerdict``). A status line per module, its
//  diagnostics raw beneath it, then the pass or failure line; any failed module exits 1 after every
//  module has been judged.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension DocsCommand {
    /// Checks `moduleFilter`, or every catalog's module.
    func check(moduleFilter: String?, root: URL, environment: [String: String]) async throws {
        let modules = moduleFilter.map { [$0] }
            ?? DocsCatalogs.moduleNames(catalogPaths: DocsCatalogs.catalogPaths(root: root))
        try Self.remove(DocsCheckInvocation.buildDirectory)

        var failed: [String] = []
        for module in modules {
            let (log, status) = try await docbuild(module: module, environment: environment)
            let verdict = DocsCheckVerdict(module: module, log: log, exitStatus: status)
            ArmadorLog.output.info("\(verdict.statusLine(module: module))")
            for line in verdict.detailLines {
                print(line)
            }
            if verdict.failed {
                failed.append(module)
            }
        }

        guard failed.isEmpty else {
            ArmadorLog.output.info("\(DocsCheckInvocation.failureLine(failed: failed))")
            throw ExitCode(1)
        }
        ArmadorLog.output.info("\(DocsCheckInvocation.passLine(moduleCount: modules.count))")
    }

    /// One module's docbuild: its combined output and exit status. A program that cannot be launched
    /// counts as its exit status (127 / 126), like any other failed build.
    func docbuild(module: String, environment: [String: String]) async throws -> (log: String, status: Int32) {
        do {
            let log = try await Shell.run("xcodebuild",
                                          DocsCheckInvocation.xcodebuildArguments(module: module),
                                          environment: environment,
                                          stream: false)
            return (log, 0)
        } catch let error as CommandError {
            return (error.output, error.exitCode)
        }
    }
}
