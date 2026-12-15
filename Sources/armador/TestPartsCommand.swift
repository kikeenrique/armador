//
//  TestPartsCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test-parts` — one group of the repository's parts file run at the same time, each part on
//  its own simulator, each run an `armador test --without-building` child out of one test-products
//  bundle. specs/build-and-commands.md § Tests, *`test-parts`*.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct TestPartsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-parts",
        abstract: "Run one group of a parts file: its parts at the same time, each on its own simulator.",
        discussion: """
        Every run is a child `armador test ios <scheme> --label <label> --device <device> \
        --without-building --test-products <path> -testPlan <plan>`, so each writes its own \
        build/TestResults-<label>[-<device suffix>].xcresult, log, summary and run record in the current \
        test session: the child adds the device's suffix to <label> once (iPad, DuoCover, DuoInner; none \
        for the iPhone). The devices are prepared one after another first (booted, then the scheme's apps \
        reset in place when the first run says erase: true, or shut down and erased first for erase: \
        "device"); then the parts start together, and a part's runs go one after another on its \
        device (the Duo's cover, then its inner display, each child's UI tests setting the hinge). A run \
        with onlyTesting selectors takes only those tests of its plan. Every line a run prints \
        is prefixed with [<label>]. Exit: the first red run's code, in file order; 0 when every run is \
        green.
        """
    )

    @Argument(help: "The group of the parts file to run.")
    var group: String

    @Option(name: .customLong("file"), help: "The parts file (relative: to the repository root).")
    var file: String

    @Option(name: .customLong("test-products"),
            help: """
            The .xctestproducts bundle every run takes its tests from without building (relative: to the \
            repository root). Runs never compile: runs at once would build into one DerivedData.
            """)
    var testProducts: String

    @Flag(name: .customLong("archive-results"), help: "Forwarded to every run's armador test.")
    var archiveResults: Bool = false

    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.testHelp)
    var route: XcodebuildRoute = .testDefault

    @Option(name: .customLong("slow-threshold"), help: "Forwarded to every run's armador test.")
    var slowThreshold: Double?

    /// Forwarded as typed: each run's label is unique in its group, so each child fills its own
    /// `build/TestFixtures-<label>` and no two parts share a copy.
    @OptionGroup var fixtureCopies: FixtureCopiesOptions

    /// Every run is an `armador test ios` child, which would refuse an app without iOS only after the
    /// devices were erased and booted; refused here first instead.
    func validate() throws {
        try Platform.iOS.requireDeclared()
    }

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let fileURL = URL(fileURLWithPath: file, relativeTo: layout.root).standardizedFileURL
        let products = URL(fileURLWithPath: testProducts, relativeTo: layout.root).standardizedFileURL
        let text = try String(contentsOf: fileURL, encoding: .utf8)
        // `check-test-plans` checks only `TestParts.json`, so a file under another name gets the same
        // check here, before any simulator or build starts; a broken file is the file's fault, not the
        // command line's.
        let problems = TestPlanCheck.partsFileProblems(text, path: file)
        guard problems.isEmpty else {
            try CheckFailure.stop(problems.map { "✗ \($0)" })
        }
        let partsFile: TestPartsFile
        let selected: TestPartsGroup
        do {
            partsFile = try TestPartsFile.decode(Data(text.utf8), path: file)
            selected = try partsFile.group(named: group)
        } catch {
            throw ValidationError(error.message)
        }
        guard FileManager.default.fileExists(atPath: products.path) else {
            throw ValidationError("--test-products: no test products at \(products.path)")
        }
        let partLines = selected.parts.map { "\($0.name) (\($0.runs.map(\.runLabel).joined(separator: " → ")))" }
        let summary = partLines.joined(separator: " ‖ ")
        ArmadorLog.diagnostics.info("▶ parts: \(selected.name) from \(file) — \(summary)")

        let (developerDirectory, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        let devices = try TestPartsDevices(developerDirectory: developerDirectory,
                                           toolchainEnvironment: toolchainEnvironment,
                                           bundleIdentifiers: FactsAccess.facts()
                                               .installedBundleIdentifiers(ofScheme: partsFile.scheme))
        let unprepared = await devices.prepareFirstRuns(of: selected.parts)

        let context = TestPartsContext(scheme: partsFile.scheme,
                                       forwarded: forwardedOptions(products: products),
                                       program: Self.ownProgram,
                                       subcommand: TestCommand.configuration.commandName ?? "test",
                                       devices: devices)
        let clock = ContinuousClock()
        let start = clock.now
        let outcomes = await withTaskGroup(of: [TestPartOutcome].self) { tasks in
            for part in selected.parts {
                tasks.addTask {
                    await Self.runPart(part, context: context, prepared: !unprepared.contains(part.name))
                }
            }
            var finished: [TestPartOutcome] = []
            for await partOutcomes in tasks {
                finished += partOutcomes
            }
            return finished
        }
        // File order, so the verdict and the closing lines do not depend on which part ended first.
        let ordered = selected.runs.compactMap { run in outcomes.first { $0.label == run.runLabel } }
        for outcome in ordered {
            ArmadorLog.diagnostics.log(level: outcome.exitCode == 0 ? .info : .error, "\(outcome.line)")
        }
        let elapsed = (clock.now - start).components
        let groupWall = TestPartOutcome.wall(Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
        ArmadorLog.diagnostics.info("▶ parts wall: \(selected.name) \(groupWall) after the devices were ready")
        if let exitCode = TestPartOutcome.exitCode(of: ordered) {
            throw ExitCode(exitCode)
        }
        ArmadorLog.output.info("✓ parts OK: \(selected.name)")
    }

    /// The options every run's `armador test` gets: the split run out of `products`, and the caller's
    /// archive, route, slow-test threshold and fixture copies.
    private func forwardedOptions(products: URL) -> [String] {
        var options = ["--without-building", "--test-products=\(products.path)", "--xcodebuild=\(route.rawValue)"]
        if archiveResults {
            options.append("--archive-results")
        }
        if let slowThreshold {
            options.append("--slow-threshold=\(slowThreshold)")
        }
        return options + fixtureCopies.arguments
    }
}
