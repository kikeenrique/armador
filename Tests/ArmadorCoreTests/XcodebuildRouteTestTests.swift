//
//  XcodebuildRouteTestTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test --xcodebuild direct|via-tuist` (`XcodebuildRoute`, test side): the default launches the
//  xcodebuild line itself; `via-tuist` wraps that same line as
//  `tuist xcodebuild <action> <options> …` with the options each action accepts; anything else is not a
//  route.
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcodebuildRoute — armador test's program and argv")
struct XcodebuildRouteTestTests {
    private static let products = URL(fileURLWithPath: "/repo/build/Spike.xctestproducts")

    private func makeInvocation(mode: TestBuildMode = .buildAndTest) -> TestInvocation {
        TestInvocation(
            scheme: "ExampleApp-Tests",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
            resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-Unit-macOS.xcresult"),
            parallel: false,
            workers: nil,
            extraArguments: ["-testPlan", "Logic", "-only-testing:SomeTests/SomeSuite"],
            mode: mode
        )
    }

    @Test("the test default is direct, launching xcodebuild's own argv unchanged")
    func defaultIsDirect() {
        // Given: a build-and-test invocation and the route a run gets without `--xcodebuild`.
        let invocation = makeInvocation()
        let route = XcodebuildRoute.testDefault

        // When: the route's command is built.
        let command = route.command(for: invocation)

        // Then: the program is `xcodebuild` and the argv is exactly `xcodebuildArguments`, untouched.
        #expect(route == .direct)
        #expect(command.program == "xcodebuild")
        #expect(command.arguments == invocation.xcodebuildArguments)
        #expect(route.testLineFilter == nil, "a direct xcodebuild stream is left as xcodebuild wrote it")
        #expect(route.testSummary == "direct", "the `▶ xcodebuild:` banner names the route")
    }

    @Test("via-tuist wraps test and test-without-building with --verbose --skip-quarantine",
          arguments: [TestBuildMode.buildAndTest, .testWithoutBuilding(products: products)])
    func viaTuistWrapsTestActions(mode: TestBuildMode) {
        // Given: an invocation that runs tests, in either mode that does.
        let invocation = makeInvocation(mode: mode)
        let xcodebuild = invocation.xcodebuildArguments

        // When: the via-tuist route's command is built.
        let command = XcodebuildRoute.viaTuist.command(for: invocation)

        // Then: `tuist xcodebuild <action> --verbose --skip-quarantine <rest of xcodebuild's argv>`.
        let expected = ["xcodebuild", mode.action, "--verbose", "--skip-quarantine"] + xcodebuild.dropFirst()
        #expect(command.program == "tuist")
        #expect(command.arguments == expected)
    }

    @Test("via-tuist wraps build-for-testing with --verbose only — that action takes no --skip-quarantine")
    func viaTuistWrapsBuildForTesting() {
        // Given: a build-for-testing invocation, which runs no test.
        let invocation = makeInvocation(mode: .buildForTesting(products: Self.products))
        let xcodebuild = invocation.xcodebuildArguments

        // When: the via-tuist route's command is built.
        let command = XcodebuildRoute.viaTuist.command(for: invocation)

        // Then: `--verbose` alone after the action, and no quarantine flag that xcodebuild would receive.
        #expect(command.arguments == ["xcodebuild", "build-for-testing", "--verbose"] + xcodebuild.dropFirst())
        #expect(!command.arguments.contains("--skip-quarantine"))
    }

    @Test("only the two route names are values; the program names and other spellings are refused",
          arguments: ["xcodebuild", "tuist", "viaTuist", "via_tuist", "Direct", "VIA-TUIST", "", "bazel"])
    func unknownValueIsRejected(value: String) {
        // Given/When:a value ArgumentParser would hand to `init(rawValue:)` for `--xcodebuild`.
        let route = XcodebuildRoute(rawValue: value)

        // Then: there is no such route, so the invocation fails before the run starts.
        #expect(route == nil, "'\(value)' must not parse as a route")
    }

    @Test("the two accepted values are exactly direct and via-tuist, launching xcodebuild and tuist")
    func acceptedValues() {
        // Given/When:every route's raw value and program.
        let values = XcodebuildRoute.allCases.map(\.rawValue)
        let programs = XcodebuildRoute.allCases.map(\.program)

        // Then: the two names `--xcodebuild` documents, and the program each launches.
        #expect(values == ["direct", "via-tuist"])
        #expect(programs == ["xcodebuild", "tuist"])
    }

    @Test("both xcsift passes read the raw log through the invocation's line filter, and the log is kept whole")
    func xcsiftPassesAreFiltered() throws {
        // Given: the `armador` target's sources, climbed from this file (it has no test target of its own).
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .appendingPathComponent("Sources/armador")
        func text(_ name: String) throws -> String {
            try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
        }

        // When: the TOON pass (TestCommand), the JSON pass and the test line are read.
        let command = try text("TestCommand.swift")
        let summaryPass = try text("XcsiftSummaryPass.swift")
        let testLine = try text("TestCommand+TestLine.swift")

        // Then: each xcsift pass applies the invocation's filter (its content by mode: TestInvocationModeTests),
        // so the two agree on what a run's log says; the tee writing the log has neither, so the saved log
        // stays a full (redacted) record.
        #expect(command.contains("lineFilter: invocation.xcsiftLineFilter(recordingIn: letThrough)"),
                "the TOON pass must be filtered, and must record what it lets through")
        #expect(summaryPass.contains("inputLineFilter: invocation.xcsiftLineFilter()"), "the JSON pass must be filtered")
        #expect(!testLine.contains("XcodebuildOutputBoundary") && !testLine.contains("xcsiftLineFilter"),
                "the raw log itself is never truncated")
    }
}
