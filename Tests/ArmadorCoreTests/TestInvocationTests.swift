//
//  TestInvocationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestInvocation")
struct TestInvocationTests {
    private func makeInvocation(parallel: Bool = true,
                                workers: Int? = 3,
                                extraArguments: [String] = []) -> TestInvocation {
        TestInvocation(
            scheme: "ExampleApp-Logic",
            destination: "platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
            resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-Unit.xcresult"),
            parallel: parallel,
            workers: workers,
            extraArguments: extraArguments
        )
    }

    @Test("parallel simulator run carries the worker cap and timeouts")
    func parallelArguments() {
        let arguments = makeInvocation().xcodebuildArguments
        #expect(arguments == [
            "test",
            "-workspace", "/repo/ExampleApp.xcworkspace",
            "-scheme", "ExampleApp-Logic",
            "-destination", "platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5",
            "-parallel-testing-enabled", "YES",
            "-maximum-parallel-testing-workers", "3",
            "-test-timeouts-enabled", "YES",
            "-default-test-execution-time-allowance", "120",
            "-maximum-test-execution-time-allowance", "300",
            "-resultBundlePath", "/repo/build/TestResults-Unit.xcresult"
        ])
    }

    @Test("nil workers lets xcodebuild auto-size (no cap flag)")
    func autoSizedWorkers() {
        let arguments = makeInvocation(workers: nil).xcodebuildArguments
        #expect(arguments.contains("-parallel-testing-enabled"))
        #expect(!arguments.contains("-maximum-parallel-testing-workers"))
    }

    @Test("macOS in-process run omits the parallel flags but keeps timeouts")
    func macOSArguments() {
        let arguments = makeInvocation(parallel: false, workers: nil).xcodebuildArguments
        #expect(!arguments.contains("-parallel-testing-enabled"))
        #expect(arguments.contains("-test-timeouts-enabled"))
    }

    @Test("extra xcodebuild arguments append at the end")
    func extraArguments() {
        let arguments = makeInvocation(extraArguments: ["-retry-tests-on-failure", "-test-iterations", "3"])
            .xcodebuildArguments
        #expect(arguments.suffix(3) == ["-retry-tests-on-failure", "-test-iterations", "3"])
    }

    @Test("-only-testing in the extras trips the tripwire flag")
    func onlyTestingDetection() {
        #expect(makeInvocation(extraArguments: ["-only-testing:Target/Suite"]).scopesWithOnlyTesting)
        #expect(!makeInvocation(extraArguments: ["-skip-testing:Target"]).scopesWithOnlyTesting)
    }

    @Test("default scheme: full workspace on iOS/visionOS, macOS-adopted module on macOS")
    func defaultSchemes() {
        #expect(TestInvocation.defaultScheme(for: .iOS) == "ExampleApp-Workspace")
        #expect(TestInvocation.defaultScheme(for: .visionOS) == "ExampleApp-Workspace")
        #expect(TestInvocation.defaultScheme(for: .macOS) == "Sample3DKit")
    }

    @Test("result bundle and raw log derive from the label")
    func labelledPaths() {
        let buildDir = URL(fileURLWithPath: "/repo/build")
        #expect(TestInvocation.resultBundleURL(label: "", buildDir: buildDir).lastPathComponent == "TestResults.xcresult")
        #expect(TestInvocation.resultBundleURL(label: "Unit", buildDir: buildDir).lastPathComponent
            == "TestResults-Unit.xcresult")
        #expect(TestInvocation.rawLogURL(label: "", buildDir: buildDir).lastPathComponent == "xcodebuild.log")
        #expect(TestInvocation.rawLogURL(label: "Snapshot", buildDir: buildDir).lastPathComponent
            == "xcodebuild-Snapshot.log")
    }
}
