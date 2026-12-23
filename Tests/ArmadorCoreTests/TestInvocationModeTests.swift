//
//  TestInvocationModeTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The two halves of a split run (`TestBuildMode`): build-for-testing writes an `.xctestproducts`
//  bundle and runs no test; test-without-building runs from that bundle and names no workspace or
//  scheme. Both keep the result bundle and the forwarded arguments. The build-and-test run is
//  `TestInvocationTests` and `TestInvocationPlanTests`.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestInvocation build modes")
struct TestInvocationModeTests {
    private static let products = URL(fileURLWithPath: "/repo/build/Spike.xctestproducts")

    private func makeInvocation(mode: TestBuildMode,
                                extraArguments: [String] = ["-testPlan", "Snapshot"]) -> TestInvocation {
        TestInvocation(
            scheme: "ExampleApp-Tests",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
            resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-Snapshot-macOS.xcresult"),
            parallel: false,
            workers: nil,
            extraArguments: extraArguments,
            mode: mode
        )
    }

    /// The value after `flag` in `arguments`, or `nil` when the flag is absent.
    private func value(of flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
            return nil
        }
        return arguments[index + 1]
    }

    @Test("the default mode is the plain `test` action every lane has always run")
    func defaultModeIsTest() {
        // Given: an invocation built without a mode, as every lane builds it.
        let invocation = TestInvocation(scheme: "ExampleApp-Tests",
                                        destination: "platform=macOS,arch=arm64",
                                        workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
                                        resultBundle: URL(fileURLWithPath: "/repo/build/TestResults.xcresult"),
                                        parallel: false,
                                        workers: nil)

        // When: its arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: `test` first, the workspace named, no test-products path.
        #expect(invocation.mode == .buildAndTest)
        #expect(arguments.first == "test")
        #expect(value(of: "-workspace", in: arguments) == "/repo/ExampleApp.xcworkspace")
        #expect(!arguments.contains("-testProductsPath"))
    }

    @Test("build-for-testing names the workspace, scheme and products path, the plan last, and no tuning flag")
    func buildForTestingArguments() {
        // Given: a build-for-testing invocation of the macOS Snapshot plan.
        let invocation = makeInvocation(mode: .buildForTesting(products: Self.products))

        // When: its arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: the action, the workspace and scheme, the products path and the result bundle — and
        // none of the per-test flags, since it executes no test; the forwarded plan comes last.
        #expect(arguments.first == "build-for-testing")
        #expect(value(of: "-workspace", in: arguments) == "/repo/ExampleApp.xcworkspace")
        #expect(value(of: "-scheme", in: arguments) == "ExampleApp-Tests")
        #expect(value(of: "-destination", in: arguments) == "platform=macOS,arch=arm64")
        #expect(value(of: "-testProductsPath", in: arguments) == Self.products.path)
        #expect(value(of: "-resultBundlePath", in: arguments) == "/repo/build/TestResults-Snapshot-macOS.xcresult")
        for flag in ["-test-timeouts-enabled", "-parallel-testing-enabled", "-collect-test-diagnostics"] {
            #expect(!arguments.contains(flag), "build-for-testing runs no test, so it writes no \(flag)")
        }
        #expect(arguments.suffix(2) == ["-testPlan", "Snapshot"])
    }

    @Test("build-for-testing writes no tuning flag even without a plan")
    func buildForTestingWithoutPlan() {
        // Given: a build-for-testing invocation with no `-testPlan` — where a test run would write
        // armador's own defaults.
        let invocation = makeInvocation(mode: .buildForTesting(products: Self.products), extraArguments: [])

        // When: its arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: still no allowance or diagnostics flag.
        #expect(!arguments.contains("-test-timeouts-enabled"))
        #expect(!arguments.contains("-collect-test-diagnostics"))
    }

    @Test("test-without-building reads the products and names neither workspace nor scheme")
    func withoutBuildingArguments() {
        // Given: a test-without-building invocation of the macOS Snapshot plan.
        let invocation = makeInvocation(mode: .testWithoutBuilding(products: Self.products))

        // When: its arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: the action, the products path, the destination and the result bundle; no workspace or
        // scheme (`-testProductsPath` excludes them); the plan still forwarded, last.
        #expect(arguments.first == "test-without-building")
        #expect(value(of: "-testProductsPath", in: arguments) == Self.products.path)
        #expect(value(of: "-destination", in: arguments) == "platform=macOS,arch=arm64")
        #expect(value(of: "-resultBundlePath", in: arguments) == "/repo/build/TestResults-Snapshot-macOS.xcresult")
        #expect(!arguments.contains("-workspace"))
        #expect(!arguments.contains("-scheme"))
        #expect(arguments.suffix(2) == ["-testPlan", "Snapshot"])
    }

    @Test("test-without-building writes the same tuning a build-and-test run writes")
    func withoutBuildingKeepsTuning() {
        // Given: the same invocation in both running modes, once with a plan and once without.
        for extra in [["-testPlan", "UITests"], []] {
            let combined = makeInvocation(mode: .buildAndTest, extraArguments: extra).xcodebuildArguments
            let split = makeInvocation(mode: .testWithoutBuilding(products: Self.products), extraArguments: extra)
                .xcodebuildArguments

            // When: the action and the workspace/scheme/products words are set aside.
            let dropped: Set = [
                "-workspace",
                "-scheme",
                "-testProductsPath",
                "/repo/ExampleApp.xcworkspace",
                "ExampleApp-Tests",
                Self.products.path
            ]
            let combinedRest = combined.dropFirst().filter { !dropped.contains($0) }
            let splitRest = split.dropFirst().filter { !dropped.contains($0) }

            // Then: every other argument is identical, in order.
            #expect(combinedRest == splitRest, "extra: \(extra)")
        }
    }

    @Test("build-for-testing's xcsift pass fails on a warning; a running mode's pass never does")
    func buildForTestingFailsOnWarnings() {
        // Given: the same plan in each of the three modes.
        let build = makeInvocation(mode: .buildForTesting(products: Self.products))
        let run = makeInvocation(mode: .testWithoutBuilding(products: Self.products))
        let both = makeInvocation(mode: .buildAndTest)

        // When/Then: build-for-testing compiles every test target and runs no test, so its log holds
        // only build output and xcsift turns a warning into a failed exit (`-W` promotes, `-E` exits).
        #expect(build.xcsiftArguments == ["-w", "-W", "-E", "-f", "toon", "--slow-threshold", "1.0"])
        // A running mode's verdict stays xcodebuild's: its log also carries test-time output.
        for invocation in [run, both] {
            #expect(!invocation.xcsiftArguments.contains("-W"), "\(invocation.mode)")
            #expect(!invocation.xcsiftArguments.contains("-E"), "\(invocation.mode)")
        }
    }

    @Test("build-for-testing reads its log through the trait-set filter; a running mode through the boundary alone")
    func onlyBuildForTestingHoldsBackTheTraitSetWarning() throws {
        // Given: the same plan in each of the three modes.
        let build = makeInvocation(mode: .buildForTesting(products: Self.products))
        let running = [
            makeInvocation(mode: .testWithoutBuilding(products: Self.products)),
            makeInvocation(mode: .buildAndTest)
        ]

        // When: each gives the line filter of its xcsift passes.
        let filter = try #require(build.xcsiftLineFilter() as? AssetCatalogTraitSetFilter)

        // Then: every mode keeps the boundary's test-run form, and only build-for-testing wraps it.
        let boundary = XcodebuildOutputBoundary(afterMarker: .testResults)
        #expect(filter.boundary == boundary)
        for invocation in running {
            #expect(invocation.xcsiftLineFilter() as? XcodebuildOutputBoundary == boundary, "\(invocation.mode)")
        }
    }

    @Test("the 0-test tripwire applies to a running mode only")
    func tripwireOnlyWhenTestsRun() {
        // Given: the same `-only-testing:` scope in each of the three modes.
        let scope = ["-only-testing:FeatureSearchSnapshotTests"]
        let build = makeInvocation(mode: .buildForTesting(products: Self.products), extraArguments: scope)
        let run = makeInvocation(mode: .testWithoutBuilding(products: Self.products), extraArguments: scope)
        let both = makeInvocation(mode: .buildAndTest, extraArguments: scope)

        // When/Then: a build-for-testing run executes no test, so it never trips "matched 0 tests".
        #expect(!build.scopesWithOnlyTesting)
        #expect(run.scopesWithOnlyTesting)
        #expect(both.scopesWithOnlyTesting)
    }
}
