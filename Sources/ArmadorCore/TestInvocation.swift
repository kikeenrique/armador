//
//  TestInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador test` invocation (ADR-0022, replacing `run_suite` in mise/lib/test-common.sh): the
//  SINGLE place that assembles `xcodebuild test` arguments. Every suite goes through here — the full
//  workspace run, Logic, Snapshot, Accessibility, UITests, Record, SceneKit — so the worker cap,
//  per-test timeout, destination, and per-suite result bundle are applied STRUCTURALLY; no task can
//  forget the cap because none writes its own `xcodebuild test` line. Pure and unit-testable.
//

import Foundation
import ReleaseCore

public struct TestInvocation: Sendable {
    public let scheme: String
    public let destination: String
    public let workspace: URL
    public let resultBundle: URL
    /// Simulator suites run parallel clones (worker-capped); native macOS tests run in-process, so the
    /// parallel-testing flags are omitted there.
    public let parallel: Bool
    public let workers: Int?
    public let defaultAllowance: String
    public let maximumAllowance: String
    public let extraArguments: [String]

    /// Whether the caller scoped with `-only-testing` — drives the 0-test tripwire (a filter that
    /// matches nothing is a vacuous exit-0 "success" that runs and records nothing).
    public var scopesWithOnlyTesting: Bool {
        extraArguments.contains { $0.hasPrefix("-only-testing") }
    }

    /// Arguments for `xcodebuild` — mirrors the shell `run_suite`: per-test timeouts on every suite
    /// (an infinite hang becomes a fast, diagnosable per-test failure — the 2026-07-07 CI outage),
    /// the result bundle per label, and the worker cap when parallel.
    public var xcodebuildArguments: [String] {
        var arguments = [
            "test",
            "-workspace", workspace.path,
            "-scheme", scheme,
            "-destination", destination
        ]
        if parallel {
            arguments += ["-parallel-testing-enabled", "YES"]
            if let workers {
                arguments += ["-maximum-parallel-testing-workers", String(workers)]
            }
        }
        arguments += [
            "-test-timeouts-enabled", "YES",
            "-default-test-execution-time-allowance", defaultAllowance,
            "-maximum-test-execution-time-allowance", maximumAllowance,
            "-resultBundlePath", resultBundle.path
        ]
        return arguments + extraArguments
    }

    public init(scheme: String,
                destination: String,
                workspace: URL,
                resultBundle: URL,
                parallel: Bool,
                workers: Int?,
                defaultAllowance: String = "120",
                maximumAllowance: String = "300",
                extraArguments: [String] = []) {
        self.scheme = scheme
        self.destination = destination
        self.workspace = workspace
        self.resultBundle = resultBundle
        self.parallel = parallel
        self.workers = workers
        self.defaultAllowance = defaultAllowance
        self.maximumAllowance = maximumAllowance
        self.extraArguments = extraArguments
    }

    /// Default scheme per platform: iOS/visionOS run the full workspace; native macOS defaults to the
    /// historically macOS-test-adopted module. (Since ADR-0019 the snapshot stack IS macOS-capable —
    /// run it explicitly via `armador test macos ExampleApp-Snapshot`, as `test-snapshot --macos` does.)
    public static func defaultScheme(for platform: Platform) -> String {
        switch platform {
        case .iOS,
             .visionOS:
            "ExampleApp-Workspace"
        case .macOS:
            "Sample3DKit"
        }
    }

    /// `build/TestResults.xcresult` for the full run (empty label), else `build/TestResults-<label>.xcresult`.
    public static func resultBundleURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "TestResults.xcresult" : "TestResults-\(label).xcresult")
    }

    /// The raw xcodebuild log tee'd beside the bundle — a killed hang leaves a partial log on disk
    /// showing exactly where it stalled; xcsift post-processes this same file for the summary.
    public static func rawLogURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "xcodebuild.log" : "xcodebuild-\(label).log")
    }
}
