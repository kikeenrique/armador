//
//  TestRunnerTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test --runner xcodebuild|tuist` (`TestRunner`): the default launches exactly the xcodebuild
//  line every lane always ran; `tuist` wraps that same line as `tuist xcodebuild <action> <options> …`
//  with the options each action accepts; anything else is not a runner.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunner program and argv")
struct TestRunnerTests {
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

    @Test("the default runner is xcodebuild, launching xcodebuild's own argv unchanged")
    func defaultRunnerIsPlainXcodebuild() {
        // Given: a build-and-test invocation and the runner a run gets without `--runner`.
        let invocation = makeInvocation()
        let runner = TestRunner.defaultRunner

        // When: the runner's command is built.
        let command = runner.command(for: invocation)

        // Then: the program is `xcodebuild` and the argv is exactly `xcodebuildArguments`, untouched.
        #expect(runner == .xcodebuild)
        #expect(command.program == "xcodebuild")
        #expect(command.arguments == invocation.xcodebuildArguments)
        #expect(!runner.redactsRawLog, "a plain xcodebuild log is left as xcodebuild wrote it")
    }

    @Test("tuist wraps test and test-without-building with --verbose --skip-quarantine",
          arguments: [TestBuildMode.buildAndTest, .testWithoutBuilding(products: products)])
    func tuistWrapsTestActions(mode: TestBuildMode) {
        // Given: an invocation that runs tests, in either mode that does.
        let invocation = makeInvocation(mode: mode)
        let xcodebuild = invocation.xcodebuildArguments

        // When: the tuist runner's command is built.
        let command = TestRunner.tuist.command(for: invocation)

        // Then: `tuist xcodebuild <action> --verbose --skip-quarantine <rest of xcodebuild's argv>`.
        let expected = ["xcodebuild", mode.action, "--verbose", "--skip-quarantine"] + xcodebuild.dropFirst()
        #expect(command.program == "tuist")
        #expect(command.arguments == expected)
        #expect(TestRunner.tuist.redactsRawLog)
    }

    @Test("tuist wraps build-for-testing with --verbose only — that action takes no --skip-quarantine")
    func tuistWrapsBuildForTesting() {
        // Given: a build-for-testing invocation, which runs no test.
        let invocation = makeInvocation(mode: .buildForTesting(products: Self.products))
        let xcodebuild = invocation.xcodebuildArguments

        // When: the tuist runner's command is built.
        let command = TestRunner.tuist.command(for: invocation)

        // Then: `--verbose` alone after the action, and no quarantine flag that xcodebuild would receive.
        #expect(command.arguments == ["xcodebuild", "build-for-testing", "--verbose"] + xcodebuild.dropFirst())
        #expect(!command.arguments.contains("--skip-quarantine"))
    }

    @Test("only the two runner names are values; anything else, a different case included, is refused",
          arguments: ["bazel", "Tuist", "XCODEBUILD", "", "tuist xcodebuild"])
    func unknownValueIsRejected(value: String) {
        // Given / When: a value ArgumentParser would hand to `init(rawValue:)` for `--runner`.
        let runner = TestRunner(rawValue: value)

        // Then: there is no such runner, so the invocation fails before the run starts.
        #expect(runner == nil, "'\(value)' must not parse as a runner")
    }

    @Test("the two accepted values are exactly xcodebuild and tuist")
    func acceptedValues() {
        // Given / When: every runner's raw value.
        let values = TestRunner.allCases.map(\.rawValue)

        // Then: the two names `--runner` documents, and each is also the program it launches.
        #expect(values == ["xcodebuild", "tuist"])
        #expect(TestRunner.allCases.allSatisfy { $0.program == $0.rawValue })
    }
}
