//
//  TestCommand+BuildMode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run's build mode — build and test, build-for-testing, or test-without-building (`TestBuildMode`;
//  the CI use is `documentation/specs/testing-strategy.md` § The matrix, as wired) — and the invocation
//  built in it: resolving the mode from the three split-mode options, readying the `.xctestproducts`
//  path, assembling the `TestInvocation`, and the closing line. Split out of `TestCommand.swift`
//  (SwiftLint's body limits); the members are internal rather than private only because they live in
//  this file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// The build mode the three split-mode options name (``TestBuildMode/resolve``), or why not.
    func buildMode(root: URL) -> Result<TestBuildMode, TestBuildModeError> {
        TestBuildMode.resolve(buildForTesting: buildForTesting,
                              withoutBuilding: withoutBuilding,
                              testProducts: testProducts,
                              root: root)
    }

    /// The run's build mode. `validate()` already refused an invalid combination, so the build-and-test
    /// fallback is unreachable in practice.
    func resolvedBuildMode(root: URL) -> TestBuildMode {
        (try? buildMode(root: root).get()) ?? .buildAndTest
    }

    /// Readies the `.xctestproducts` path of a split run before xcodebuild starts. Build-for-testing
    /// replaces a bundle left by an earlier run (this run's output, like the result bundle, so a stale
    /// bundle can never be shipped as this run's); test-without-building fails at once, naming the
    /// path, when there is no bundle to read.
    func prepareTestProducts(for mode: TestBuildMode) throws {
        switch mode {
        case .buildAndTest:
            return
        case let .buildForTesting(products):
            try? FileManager.default.removeItem(at: products)
            try FileManager.default.createDirectory(at: products.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
        case let .testWithoutBuilding(products):
            guard FileManager.default.fileExists(atPath: products.path) else {
                throw ValidationError("--without-building: no test products at \(products.path)")
            }
        }
    }

    /// `destination` is already UDID-based for a simulator (TC-70), resolved by `SimulatorEnsure`
    /// in ``run()`` so the device is known to exist before xcodebuild is asked to address it.
    func makeInvocation(layout: ReleaseLayout,
                        destination: String,
                        parallel: Bool,
                        workers: Int?,
                        explicitOptions: TestTuningOptions) -> TestInvocation {
        TestInvocation(
            scheme: scheme ?? TestInvocation.defaultScheme(for: platform),
            destination: destination,
            workspace: layout.root.appendingPathComponent(ReleaseConfig.workspaceName),
            resultBundle: TestInvocation.resultBundleURL(label: label, buildDir: layout.buildDir),
            parallel: parallel,
            workers: workers,
            defaultAllowance: defaultAllowance ?? TestInvocation.defaultAllowanceSeconds,
            maximumAllowance: maxAllowance ?? TestInvocation.maximumAllowanceSeconds,
            slowThreshold: slowThreshold,
            // Verbatim, in the order they were typed: this command adds no `-only-testing:` and no
            // `-skip-testing:` of its own, because it knows of no suite to add one for.
            extraArguments: xcodebuildArguments,
            explicitOptions: explicitOptions,
            mode: resolvedBuildMode(root: layout.root)
        )
    }

    /// The closing line of a green run: the products written by a build-for-testing run, else the
    /// usual "tests OK".
    func successLine(for invocation: TestInvocation) -> String {
        if let products = invocation.mode.testProducts, !invocation.mode.runsTests {
            return "✓ test products built: \(platform.rawValue) \(invocation.scheme) → \(products.path)"
        }
        return "✓ tests OK: \(platform.rawValue) \(invocation.scheme)"
    }
}
