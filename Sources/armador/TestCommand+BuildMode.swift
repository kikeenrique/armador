//
//  TestCommand+BuildMode.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The run's build mode (`TestBuildMode`) and the `TestInvocation` built in it
//  (specs/build-and-commands.md § Build once, test elsewhere). Internal rather than private only because
//  they live in their own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// The build mode the three split-mode options name (`TestBuildMode.resolve`), or why not — also
    /// when `--clean` is asked of a mode that does not build (`TestBuildMode.cleanRefusal`).
    func buildMode(root: URL) -> Result<TestBuildMode, TestBuildModeError> {
        let mode = TestBuildMode.resolve(buildForTesting: buildForTesting,
                                         withoutBuilding: withoutBuilding,
                                         testProducts: testProducts,
                                         root: root)
        if clean, case let .success(resolved) = mode, let refusal = resolved.cleanRefusal {
            return .failure(TestBuildModeError(refusal))
        }
        return mode
    }

    /// Readies the run before xcodebuild starts: the test-products path (``prepareTestProducts(for:)``),
    /// then, with `--clean`, the clean of the workspace's targets for the run's destination
    /// (`XcodebuildClean`), which `validate()` allows only in a mode that builds.
    func prepareBuild(for invocation: TestInvocation) async throws {
        try prepareTestProducts(for: invocation.mode)
        if clean {
            try await XcodebuildClean(workspace: invocation.workspace, destination: invocation.destination).run()
        }
    }

    /// The run's build mode. `validate()` already refused an invalid combination, so the build-and-test
    /// fallback is unreachable in practice.
    func resolvedBuildMode(root: URL) -> TestBuildMode {
        (try? buildMode(root: root).get()) ?? .buildAndTest
    }

    /// Readies the `.xctestproducts` path of a split run before xcodebuild starts. Build-for-testing
    /// removes an earlier bundle, so a stale one is never shipped as this run's; test-without-building
    /// fails at once, naming the path, when there is no bundle to read.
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

    /// The run's `TestInvocation`; `destination` is the UDID-based one `SimulatorEnsure` resolved, so
    /// the device exists before xcodebuild addresses it.
    func makeInvocation(layout: ReleaseLayout,
                        destination: String,
                        parallel: Bool,
                        workers: Int?,
                        explicitOptions: TestTuningOptions) -> TestInvocation {
        TestInvocation(
            scheme: scheme ?? TestInvocation.defaultScheme(for: platform),
            destination: destination,
            workspace: WorkspaceLocation.workspace(in: layout.root),
            resultBundle: TestInvocation.resultBundleURL(label: runLabel, buildDir: layout.buildDir),
            parallel: parallel,
            workers: workers,
            defaultAllowance: defaultAllowance ?? TestInvocation.defaultAllowanceSeconds,
            maximumAllowance: maxAllowance ?? TestInvocation.maximumAllowanceSeconds,
            slowThreshold: slowThreshold,
            // Verbatim and in order, then armador's two additions, neither of which names a suite: the
            // selectors of the plan's own targets on a run without building
            // (``narrowedToPlanTargets(root:)``), already in `xcodebuildArguments`, and the UITests plan's
            // configuration, which keeps a macOS run from capturing the Mac's desktop
            // (`UITestCaptureConfiguration`).
            extraArguments: UITestCaptureConfiguration.arguments(platform: platform, forwarded: xcodebuildArguments),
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
