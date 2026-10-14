//
//  XcodebuildRouteBuildTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador build|run|shot --xcodebuild via-tuist|direct` (`XcodebuildRoute+Build.swift`): the default is
//  `tuist xcodebuild build --verbose … | xcsift` (raw flags), bounded at xcodebuild's terminal marker;
//  `direct` launches the same xcodebuild arguments itself, read raw and unbounded — unchanged. Neither
//  producer gets an environment of its own any more (the TC-103 removal is retired). Source-level checks
//  pin that `armador run`/`shot` build through the same composition as `armador build`, and that the launch
//  runs with the boundary as its line filter and no producer environment — the `armador` target has no test
//  target of its own, so the checks read its sources through `#filePath`, as `RetiredEnvironmentKnobTests`
//  does.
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

    /// The `armador` target's sources, climbed from this file.
    private static let armadorSources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // ArmadorCoreTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // Armador
        .appendingPathComponent("Sources/armador")

    private static func source(_ name: String) throws -> String {
        try String(contentsOf: armadorSources.appendingPathComponent(name), encoding: .utf8)
    }

    @Test("the build default is via-tuist: tuist xcodebuild build --verbose, raw xcsift flags, bounded output")
    func defaultIsViaTuistVerbose() {
        // Given: the route a build gets without `--xcodebuild`.
        let route = XcodebuildRoute.buildDefault

        // When: its launch is composed for an iOS build.
        let launch = route.buildLaunch(for: Self.invocation)

        // Then: tuist with --verbose after the action, xcsift without --xcbeautify, and xcsift's input
        // bounded at xcodebuild's marker.
        #expect(route == .viaTuist)
        #expect(launch == BuildLaunch(
            program: "tuist",
            arguments: [
                "xcodebuild", "build", "--verbose",
                "-scheme", "ExampleApp",
                "-destination", "platform=iOS Simulator,id=<udid>",
                "-workspace", "/repo/ExampleApp.xcworkspace"
            ],
            xcsiftArguments: ["-w", "-W", "-E", "-f", "toon", "-q"],
            boundsOutputAtMarker: true
        ))
    }

    @Test("direct is unchanged: the same xcodebuild arguments launched by xcodebuild itself, read raw, unbounded")
    func directIsUnchanged() {
        // Given: `--xcodebuild direct`.
        let route = XcodebuildRoute.direct

        // When: its launch is composed for the same build.
        let launch = route.buildLaunch(for: Self.invocation)

        // Then: `xcodebuild build …` exactly as before — no Tuist option, xcsift raw and still gating
        // warnings (-W) and errors (-E), and no line filter between the two.
        #expect(launch == BuildLaunch(
            program: "xcodebuild",
            arguments: [
                "build",
                "-scheme", "ExampleApp",
                "-destination", "platform=iOS Simulator,id=<udid>",
                "-workspace", "/repo/ExampleApp.xcworkspace"
            ],
            xcsiftArguments: ["-w", "-W", "-E", "-f", "toon", "-q"],
            boundsOutputAtMarker: false
        ))
        #expect(launch.arguments == Self.invocation.xcodebuildArguments)
    }

    @Test("both routes read xcsift with the same raw flags", arguments: XcodebuildRoute.allCases)
    func sameXcsiftFlags(route: XcodebuildRoute) {
        // Given / When: the launch of either route.
        let launch = route.buildLaunch(for: Self.invocation)

        // Then: the one raw set — so actool's warning (TC-157) is enforced on both.
        #expect(launch.xcsiftArguments == BuildInvocation.xcsiftArguments)
        #expect(!launch.xcsiftArguments.contains("--xcbeautify"))
    }

    @Test("neither route passes a -derivedDataPath: both build the workspace's own DerivedData folder",
          arguments: XcodebuildRoute.allCases)
    func noDerivedDataOverride(route: XcodebuildRoute) {
        // Given / When: the launch of either route.
        let launch = route.buildLaunch(for: Self.invocation)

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
        // Given / When: the build command, the run/shot flow and the launch's runner are read.
        let build = try Self.source("BuildCommand.swift")
        let flow = try Self.source("AppRunFlow.swift")
        let launchRun = try Self.source("BuildLaunch+Run.swift")

        // Then: both callers compose through `route.buildLaunch(for:…).run()` and pipe nothing themselves,
        // and run/shot hand their own `--xcodebuild` route to the flow.
        for (name, text) in [("BuildCommand.swift", build), ("AppRunFlow.swift", flow)] {
            #expect(text.contains("route.buildLaunch(for:"), "\(name) must compose its build launch")
            #expect(!text.contains("Shell.pipe("), "\(name) must not launch a build of its own")
        }
        #expect(try Self.source("RunCommand.swift").contains("flow.build(route: route)"))
        #expect(try Self.source("ShotCommand.swift").contains("flow.build(route: route)"))
        #expect(launchRun.contains("Shell.pipe(program"))
    }

    @Test("the build's producer inherits armador's environment: no producer environment is passed")
    func producerEnvironmentIsNotStripped() throws {
        // Given: the one place a build is launched.
        let launchRun = try Self.source("BuildLaunch+Run.swift")

        // When / Then: the pipe gets no `producerEnvironment` (so `GITHUB_ACTIONS` reaches Tuist and it
        // keeps its GitHub CI attribution), and its line filter is the marker boundary when asked for.
        #expect(!launchRun.contains("producerEnvironment"), "the TC-103 removal is retired with --verbose")
        #expect(launchRun.contains("lineFilter: boundsOutputAtMarker ? XcodebuildOutputBoundary() : nil"))
    }
}
