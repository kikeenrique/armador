//
//  ResultUploadsCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador result-uploads <bundle>…` — the CI step before an `.xcresult` upload: measures each listed
/// bundle and hands the upload step only those within the limit.
///
/// The decision and every rendering are `ResultBundleUploadPlan`'s (ArmadorCore); this measures the
/// bundles, reads the runner's delivery addresses (`GITHUB_OUTPUT`, `GITHUB_STEP_SUMMARY`) and writes to
/// them. It reports, it does not gate: exit 0 whatever it found, 2 only with no bundle listed
/// (`specs/testing-strategy.md` § CI, *Result bundle uploads*).
struct ResultUploadsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "result-uploads",
        abstract: "Pick the listed result bundles at most \(ResultBundleUploadPlan.limitBytes / 1_000_000) MB "
            + "for a CI artifact upload; a larger one "
            + "stays in the runner's results archive (~/ci-results/<app name>/<run>-<attempt>/)."
    )

    @Argument(help: "The result bundles the upload step may ship, listed explicitly (no globs).")
    var bundles: [String] = []

    /// The bundle's size in bytes, summed over its regular files; `nil` when nothing is at the path.
    /// Logical sizes, read through Foundation so the measure is the same on Linux.
    static func size(of path: String) -> Int64? {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
            return nil
        }
        let url = URL(fileURLWithPath: path)
        guard isDirectory.boolValue else {
            return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys) else {
            return 0
        }
        var total: Int64 = 0
        for case let file as URL in walker {
            guard let values = try? file.resourceValues(forKeys: Set(keys)), values.isRegularFile == true else {
                continue
            }
            total += Int64(values.fileSize ?? 0)
        }
        return total
    }

    /// Appends to a runner file; a failed write is one warning, never a changed exit code.
    static func append(_ text: String, to path: String) {
        guard let handle = FileHandle(forWritingAtPath: path) else {
            ArmadorLog.diagnostics.warning("⚠︎ result-uploads: cannot open \(path) for writing")
            return
        }
        defer {
            try? handle.close()
        }
        do {
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(text.utf8))
        } catch {
            ArmadorLog.diagnostics.warning("⚠︎ result-uploads: cannot write \(path): \(error.localizedDescription)")
        }
    }

    func run() throws {
        guard !bundles.isEmpty else {
            ArmadorLog.diagnostics.error("result-uploads: list at least one result bundle")
            throw ExitCode(2)
        }
        let environment = ProcessInfo.processInfo.environment
        let plan = ResultBundleUploadPlan(
            entries: bundles.map { ResultBundleUploadPlan.Entry(path: $0, bytes: Self.size(of: $0)) },
            environment: environment
        )
        for line in plan.logLines {
            ArmadorLog.output.info("\(line)")
        }
        // Delivery addresses the runner sets per step, not switches: off GitHub the lines above are all.
        if let output = environment["GITHUB_OUTPUT"], !output.isEmpty {
            Self.append(plan.githubOutput(delimiter: "ARMADOR_\(UUID().uuidString)"), to: output)
        }
        if let summary = environment["GITHUB_STEP_SUMMARY"], !summary.isEmpty, !plan.withheld.isEmpty {
            Self.append(plan.stepSummary, to: summary)
        }
    }
}
