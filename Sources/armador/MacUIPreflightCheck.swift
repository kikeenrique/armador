//
//  MacUIPreflightCheck.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// The macOS UI preflight as `armador test` and `armador test-preflight` both run it: reads this Mac
/// and the UI-test runners left over from the checkout, prints the lines, and stops on a refusal. The
/// rules are ArmadorCore's (`MacUITestPreflight`; specs/build-and-commands.md § Tests, *The macOS UI
/// preflight*).
struct MacUIPreflightCheck {
    /// The checkout, whose left-over runners are looked for.
    let root: URL
    /// Whether the caller starts a run when the check passes.
    let startsRun: Bool

    /// Prints one line per stop and throws the refusal's exit code, or prints the ready or warning line.
    ///
    /// - Returns: The verdict on this Mac's conditions, or `nil` on a platform where none are read.
    @discardableResult
    func run() async throws -> MacUITestPreflightVerdict? {
        // Only listed and named here: ending processes stays `armador test-cleanup`'s, an explicit command.
        let runnerVerdicts = await runnersVerdicts()
        let verdict = MacUITestConditionsReader.read().map {
            MacUITestPreflight.verdict(for: $0, startsRun: startsRun)
        }
        let verdicts = [verdict] + runnerVerdicts
        for stop in MacUITestPreflight.stops(in: verdicts) {
            ArmadorLog.diagnostics.error("❌ \(stop.line)")
        }
        let exitCode = MacUITestPreflight.exitCode(for: verdicts)
        guard exitCode == 0 else {
            throw ExitCode(exitCode)
        }
        if let verdict {
            ArmadorLog.diagnostics.log(level: verdict.isWarning ? .warning : .info,
                                       "\(verdict.isWarning ? "⚠︎" : "▶") \(verdict.line)")
        }
        return verdict
    }

    /// The stop for the UI-test runners an earlier run of the checkout left running, and the stop for
    /// another checkout's macOS UI run under way; each is `nil` when there is none. A process list that
    /// cannot be read is a warning, never a stop.
    private func runnersVerdicts() async -> [MacUITestPreflightVerdict?] {
        let listing = LeftoverTestProcessListing(root: root.standardizedFileURL.path)
        let table: [ProcessTableEntry]
        do {
            table = try await LeftoverTestProcessListing.processTable()
        } catch {
            ArmadorLog.diagnostics.warning(
                "⚠︎ preflight: cannot list processes, so left-over UI-test runners are unknown — \(error)"
            )
            return []
        }
        let own = MacUITestPreflight.leftoverRunners(in: listing.plan(table: table))
        let others = MacUITestPreflight.otherRunners(in: table, besides: own)
        return [MacUITestPreflight.leftoverVerdict(for: own), MacUITestPreflight.otherRunnersVerdict(for: others)]
    }
}
