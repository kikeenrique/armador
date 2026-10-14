//
//  XcodebuildRouteBuildTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador build|run|shot --xcodebuild via-tuist|direct` (`XcodebuildRoute+Build.swift`): the default is
//  the `tuist xcodebuild build | xcsift --xcbeautify …` launch the build family always ran, byte for byte;
//  `direct` launches the same xcodebuild arguments itself, read raw by xcsift and with the environment
//  unchanged. A source-level check pins that `armador run`/`shot` build through the same composition as
//  `armador build` — the `armador` target has no test target of its own, so the check reads its sources
//  through `#filePath`, as `RetiredEnvironmentKnobTests` does.
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcodebuildRoute — the build family's launch")
struct XcodebuildRouteBuildTests {
    private static let invocation = BuildInvocation(
        scheme: "ExampleApp",
        destination: "platform=iOS Simulator,id=<udid>",
        workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
    )

    /// A GitHub runner's environment: Tuist's renderer switch, the run id, the Tuist token and a PATH.
    private static let environment = [
        "GITHUB_ACTIONS": "true",
        "GITHUB_RUN_ID": "1",
        "TUIST_TOKEN": "<token>",
        "PATH": "/usr/bin"
    ]

    @Test("the build default is via-tuist, with the argv, xcsift flags and environment of before the option")
    func defaultIsViaTuistUnchanged() {
        // Given: the route a build gets without `--xcodebuild`.
        let route = XcodebuildRoute.buildDefault

        // When: its launch is composed for an iOS build.
        let launch = route.buildLaunch(for: Self.invocation, environment: Self.environment)

        // Then: exactly the pre-option launch — tuist, the same argv literal, --xcbeautify, and
        // GITHUB_ACTIONS removed from the producer alone (TC-103).
        #expect(route == .viaTuist)
        #expect(launch == BuildLaunch(
            program: "tuist",
            arguments: [
                "xcodebuild", "build",
                "-scheme", "ExampleApp",
                "-destination", "platform=iOS Simulator,id=<udid>",
                "-workspace", "/repo/ExampleApp.xcworkspace"
            ],
            xcsiftArguments: ["--xcbeautify", "-w", "-W", "-E", "-f", "toon", "-q"],
            producerEnvironment: ["GITHUB_RUN_ID": "1", "TUIST_TOKEN": "<token>", "PATH": "/usr/bin"]
        ))
    }

    @Test("direct launches the same arguments through xcodebuild itself, read raw, environment unchanged")
    func directIsRaw() {
        // Given: `--xcodebuild direct`.
        let route = XcodebuildRoute.direct

        // When: its launch is composed for the same build.
        let launch = route.buildLaunch(for: Self.invocation, environment: Self.environment)

        // Then: `xcodebuild build …` with tuist's argv minus its leading `xcodebuild`, xcsift without
        // --xcbeautify but still gating warnings (-W) and errors (-E), and the environment as given.
        #expect(launch.program == "xcodebuild")
        #expect(launch.arguments == Array(Self.invocation.tuistArguments.dropFirst()))
        #expect(launch.arguments.first == "build")
        #expect(launch.xcsiftArguments == ["-w", "-W", "-E", "-f", "toon", "-q"])
        #expect(!launch.xcsiftArguments.contains("--xcbeautify"), "direct xcodebuild output is raw (TC-82)")
        #expect(launch.producerEnvironment == Self.environment, "xcodebuild has no GitHub renderer to switch off")
    }

    @Test("neither route passes a -derivedDataPath: both build the workspace's own DerivedData folder",
          arguments: XcodebuildRoute.allCases)
    func noDerivedDataOverride(route: XcodebuildRoute) {
        // Given / When: the launch of either route.
        let launch = route.buildLaunch(for: Self.invocation, environment: [:])

        // Then: the workspace is pinned and DerivedData is left to Xcode, as AppLocator's lookup expects.
        #expect(!launch.arguments.contains("-derivedDataPath"))
        #expect(launch.arguments.contains("-workspace"))
    }

    @Test("an unknown --xcodebuild value is refused, for the build family as for test",
          arguments: ["tuist", "xcodebuild", "bazel", "Via-Tuist", ""])
    func unknownValueIsRejected(value: String) {
        // Given / When: a value ArgumentParser would hand to `init(rawValue:)` for `--xcodebuild`.
        let route = XcodebuildRoute(rawValue: value)

        // Then: there is no such route, so the command fails before anything builds.
        #expect(route == nil, "'\(value)' must not parse as a route")
    }

    @Test("armador build, run and shot build through the one composition, and only BuildLaunch+Run launches it")
    func runAndShotShareTheComposition() throws {
        // Given: the `armador` target's sources, climbed from this file.
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .appendingPathComponent("Sources/armador")
        func text(_ name: String) throws -> String {
            try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
        }

        // When: the build command, the run/shot flow and the launch's runner are read.
        let build = try text("BuildCommand.swift")
        let flow = try text("AppRunFlow.swift")
        let launchRun = try text("BuildLaunch+Run.swift")

        // Then: both callers compose through `route.buildLaunch(for:…).run()` and pipe nothing themselves,
        // and run/shot hand their own `--xcodebuild` route to the flow.
        for (name, source) in [("BuildCommand.swift", build), ("AppRunFlow.swift", flow)] {
            #expect(source.contains("route.buildLaunch(for:"), "\(name) must compose its build launch")
            #expect(!source.contains("Shell.pipe("), "\(name) must not launch a build of its own")
        }
        #expect(try text("RunCommand.swift").contains("flow.build(route: route)"))
        #expect(try text("ShotCommand.swift").contains("flow.build(route: route)"))
        #expect(launchRun.contains("Shell.pipe(program"))
    }
}
