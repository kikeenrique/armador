//
//  XcodebuildRouteBuildTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador build|run|shot --xcodebuild via-tuist|direct` (`XcodebuildRoute+Build.swift`; the spec:
//  `specs/build-and-commands.md` § On `armador build`, `run` and `shot`). The `armador` target has no
//  test target of its own, so the checks that `run`/`shot` build through the same composition as
//  `build` read its sources through `#filePath`.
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

        // Then: `xcodebuild build …` with no Tuist option, xcsift raw and still gating
        // warnings (-W) and errors (-E), and no marker boundary between the two.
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
        // Given/When:the launch of either route.
        let launch = route.buildLaunch(for: Self.invocation)

        // Then: the one raw set — so an asset-catalog (actool) warning fails the build on both.
        #expect(launch.xcsiftArguments == BuildInvocation.xcsiftArguments)
        #expect(!launch.xcsiftArguments.contains("--xcbeautify"))
    }

    @Test("neither route passes a -derivedDataPath: both build the workspace's own DerivedData folder",
          arguments: XcodebuildRoute.allCases)
    func noDerivedDataOverride(route: XcodebuildRoute) {
        // Given/When:the launch of either route.
        let launch = route.buildLaunch(for: Self.invocation)

        // Then: the workspace is pinned and DerivedData is left to Xcode, as AppLocator's lookup expects.
        #expect(!launch.arguments.contains("-derivedDataPath"))
        #expect(launch.arguments.contains("-workspace"))
    }

    @Test("an unknown --xcodebuild value is refused, for the build family as for test",
          arguments: ["tuist", "xcodebuild", "bazel", "Via-Tuist", ""])
    func unknownValueIsRejected(value: String) {
        // Given/When:a value ArgumentParser would hand to `init(rawValue:)` for `--xcodebuild`.
        let route = XcodebuildRoute(rawValue: value)

        // Then: there is no such route, so the command fails before anything builds.
        #expect(route == nil, "'\(value)' must not parse as a route")
    }

    @Test("armador build, run and shot build through the one composition, and only BuildLaunch+Run launches it")
    func runAndShotShareTheComposition() throws {
        // Given/When:the build command, the run/shot flow and the launch's runner are read.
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

    @Test("the build's pipe holds back the trait-set warning on both routes, and filters at the marker only when asked to",
          arguments: XcodebuildRoute.allCases)
    func buildLaunchLineFilter(route: XcodebuildRoute) throws {
        // Given: the launch of either route, and the one place a build is launched.
        let launch = route.buildLaunch(for: Self.invocation)
        let launchRun = try Self.source("BuildLaunch+Run.swift")

        // When: its line filter is made.
        let filter = try #require(launch.lineFilter(recordingIn: LetThroughWarnings()) as? AssetCatalogTraitSetFilter)

        // Then: the marker boundary is under it only when the launch asks for one, and the pipe uses it.
        #expect(filter.boundary == (launch.boundsOutputAtMarker ? XcodebuildOutputBoundary() : nil))
        #expect(launchRun.contains("lineFilter: lineFilter(recordingIn: letThrough)"))
    }
}
