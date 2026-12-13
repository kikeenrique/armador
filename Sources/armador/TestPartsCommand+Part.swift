//
//  TestPartsCommand+Part.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  One part of `armador test-parts`: its runs, one after another on its device, each a child
//  `armador test`, and how each ended. Internal rather than private only because they live in their own
//  file.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

extension TestPartsCommand {
    /// This armador binary, so every run uses the same build of the tool as the group; the name the
    /// shell found it by is looked up on the same `PATH`.
    static var ownProgram: String {
        CommandLine.arguments.first ?? "armador"
    }

    /// Runs the part's runs in order and reports how each ended; never throws, so one red run leaves the
    /// part's later runs and the other parts running. A later run that asks for an erase gets its device
    /// prepared again first (``TestPartsDevices/prepare(for:)``); a failed preparation reds that run
    /// without starting it. A part whose device was not prepared for its first run (`prepared` false)
    /// reds every run without starting one.
    static func runPart(_ part: TestPart, context: TestPartsContext, prepared: Bool) async -> [TestPartOutcome] {
        guard prepared else {
            ArmadorLog.diagnostics.error("❌ part \(part.name): no run started — its device was not prepared")
            return part.runs.map { TestPartOutcome(label: $0.runLabel, device: $0.device, exitCode: 1, wallSeconds: 0) }
        }
        let clock = ContinuousClock()
        let start = clock.now
        var outcomes: [TestPartOutcome] = []
        for (index, run) in part.runs.enumerated() {
            if index > 0, run.erase != .none {
                do {
                    try await context.devices.prepare(for: run)
                } catch {
                    ArmadorLog.diagnostics.error("❌ \(run.runLabel): device not prepared — \(error)")
                    outcomes.append(TestPartOutcome(label: run.runLabel, device: run.device, exitCode: 1, wallSeconds: 0))
                    continue
                }
            }
            await outcomes.append(runOne(run, context: context))
        }
        let wall = TestPartOutcome.wall(seconds(since: start, clock: clock))
        ArmadorLog.diagnostics.info("▶ part \(part.name): \(part.runs.count) run(s), wall \(wall)")
        return outcomes
    }

    /// Runs one child `armador test` to its end. Its output reaches the console line by line, each line
    /// prefixed with the run's label.
    private static func runOne(_ run: TestPartRun, context: TestPartsContext) async -> TestPartOutcome {
        let clock = ContinuousClock()
        let start = clock.now
        let arguments = [context.subcommand] + run.testArguments(scheme: context.scheme, forwarded: context.forwarded)
        var exitCode: Int32 = 0
        do {
            try await Shell.pipe(context.program,
                                 arguments,
                                 into: "cat",
                                 [],
                                 lineFilter: TestPartLinePrefix(label: run.runLabel))
        } catch let error as CommandError {
            exitCode = error.exitCode
        } catch {
            ArmadorLog.diagnostics.error("❌ \(run.runLabel): \(error)")
            exitCode = 1
        }
        return TestPartOutcome(label: run.runLabel,
                               device: run.device,
                               exitCode: exitCode,
                               wallSeconds: seconds(since: start, clock: clock))
    }

    /// The seconds from `start` to now on `clock`.
    private static func seconds(since start: ContinuousClock.Instant, clock: ContinuousClock) -> Double {
        let elapsed = (clock.now - start).components
        return Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
    }
}
