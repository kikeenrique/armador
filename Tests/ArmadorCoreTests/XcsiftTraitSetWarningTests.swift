//
//  XcsiftTraitSetWarningTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The trait-set warning (`AssetCatalogTraitSetWarning`) read by the xcsift on PATH, with the arguments and
//  through the line filters armador's build-for-testing run and its build use. The warning alone leaves the
//  run green; any other warning beside it still fails the run.
//
//  xcsift is found on `PATH` as `XcsiftActoolWarningTests` finds it, and the suite is skipped without it.
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// The first executable `xcsift` on this process's `PATH`, or `nil` when there is none — file scope, not
/// a member, because the suite's own trait reads it and a member there is a circular macro reference.
private let xcsiftOnPath: String? = (ProcessInfo.processInfo.environment["PATH"] ?? "")
    .split(separator: ":")
    .map { "\($0)/xcsift" }
    .first { FileManager.default.isExecutableFile(atPath: $0) }

@Suite("xcsift passes a build whose only warning is the asset catalog tool's trait-set line",
       .enabled(if: xcsiftOnPath != nil,
                "xcsift is not on PATH — run `mise run test`, which puts the pinned xcsift there"))
struct XcsiftTraitSetWarningTests {
    private static let traitSetLine = "/repo/Projects/Application/Resources/Assets.xcassets: warning: "
        + "Could not get trait set for device Watch8,3 with version 27.3"

    private static let missingImageLine = "/repo/Projects/Application/Resources/Assets.xcassets:"
        + "./ProbeImage.imageset/[universal][][][][][][][][][][][][][]: warning: "
        + "The file \"ProbeImage.png\" for the image set \"ProbeImage\" does not exist."

    private static let compilerLine = "/repo/Projects/ModuleCoreKit/Tests/ModuleCoreKitTests.swift:29:30: warning: "
        + "main actor-isolated property 'isActive' can not be referenced from a nonisolated context"

    private static let buildForTesting = invocation(
        mode: .buildForTesting(products: URL(fileURLWithPath: "/repo/build/UI.xctestproducts"))
    )

    private static func invocation(mode: TestBuildMode) -> TestInvocation {
        TestInvocation(scheme: "ExampleApp-Tests",
                       destination: "platform=watchOS Simulator,id=<udid>",
                       workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
                       resultBundle: URL(fileURLWithPath: "/repo/build/TestResults.xcresult"),
                       parallel: false,
                       workers: nil,
                       mode: mode)
    }

    /// Runs xcsift over the asset catalog tool's notices section holding `lines`, then `marker`; returns its
    /// exit code and its standard output.
    private static func runXcsift(_ arguments: [String],
                                  through filter: any ShellLineFilter,
                                  lines: [String],
                                  marker: String = "** TEST BUILD SUCCEEDED **") async throws
        -> (exitCode: Int32, output: String) {
        let input = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("xcsift-trait-set-\(UUID().uuidString).log")
        let log = (["/* com.apple.actool.notices */"] + lines + [marker, ""]).joined(separator: "\n")
        try Data(log.utf8).write(to: input)
        defer {
            try? FileManager.default.removeItem(at: input)
        }
        do {
            let output = try await Shell.run("xcsift",
                                             arguments,
                                             echo: false,
                                             stream: false,
                                             mergeStandardError: false,
                                             input: input,
                                             inputLineFilter: filter,
                                             timeout: 30)
            return (0, output)
        } catch let error as CommandError {
            return (error.exitCode, error.output)
        }
    }

    @Test("a build for testing whose one warning is the trait-set line passes, and its record lists no build error",
          arguments: [traitSetLine, "warning: Could not get trait set for device AppleTV18,1 with version 27.3"])
    func buildForTestingPasses(line: String) async throws {
        // Given: a build-for-testing run's log that holds the trait-set line, with its catalog or without.
        let run = Self.buildForTesting
        let letThrough = LetThroughWarnings()

        // When: the printed pass and the silent pass read it.
        let printed = try await Self.runXcsift(run.xcsiftArguments,
                                               through: run.xcsiftLineFilter(recordingIn: letThrough),
                                               lines: [line])
        let silent = try await Self.runXcsift(run.xcsiftSummaryArguments,
                                              through: run.xcsiftLineFilter(),
                                              lines: [line])

        // Then: xcsift exits 0 with no error, the document has none either, and the line is recorded.
        #expect(printed.exitCode == 0, "\(printed.output)")
        #expect(printed.output.contains("errors: 0"), "\(printed.output)")
        let report = try #require(XcsiftTestReport.parse(silent.output), "xcsift printed a JSON document")
        #expect(report.buildErrors.isEmpty, "\(report)")
        #expect(letThrough.lines == [line])
    }

    @Test("another warning beside the trait-set line still fails a build for testing, and is its one error",
          arguments: [missingImageLine, compilerLine])
    func otherWarningsStillFail(warning: String) async throws {
        // Given: the trait-set line and a warning the app can act on.
        let run = Self.buildForTesting

        // When: the printed pass and the silent pass read them.
        let printed = try await Self.runXcsift(run.xcsiftArguments,
                                               through: run.xcsiftLineFilter(),
                                               lines: [Self.traitSetLine, warning])
        let silent = try await Self.runXcsift(run.xcsiftSummaryArguments,
                                              through: run.xcsiftLineFilter(),
                                              lines: [Self.traitSetLine, warning])

        // Then: the run fails on that warning alone.
        #expect(printed.exitCode != 0)
        #expect(printed.output.contains("errors: 1"), "\(printed.output)")
        let report = try #require(XcsiftTestReport.parse(silent.output), "xcsift printed a JSON document")
        #expect(report.buildErrors.count == 1, "\(report)")
    }

    @Test("armador build passes over the trait-set line and fails on a missing image, on both routes",
          arguments: XcodebuildRoute.allCases)
    func buildCommand(route: XcodebuildRoute) async throws {
        // Given: the launch `armador build`, `run` and `shot` use on this route.
        let launch = route.buildLaunch(for: BuildInvocation(
            scheme: "ExampleApp",
            destination: "platform=watchOS Simulator,id=<udid>",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
        ))

        // When: its xcsift reads the trait-set line alone, then with a missing image's warning.
        let alone = try await Self.runXcsift(launch.xcsiftArguments,
                                             through: launch.lineFilter(recordingIn: LetThroughWarnings()),
                                             lines: [Self.traitSetLine],
                                             marker: "** BUILD SUCCEEDED **")
        let withMissingImage = try await Self.runXcsift(launch.xcsiftArguments,
                                                        through: launch.lineFilter(recordingIn: LetThroughWarnings()),
                                                        lines: [Self.traitSetLine, Self.missingImageLine],
                                                        marker: "** BUILD SUCCEEDED **")

        // Then: the first build is green and the second is red.
        #expect(alone.exitCode == 0, "\(alone.output)")
        #expect(withMissingImage.exitCode != 0)
        #expect(withMissingImage.output.contains("errors: 1"), "\(withMissingImage.output)")
    }

    @Test("a run that tests still counts the trait-set line as a warning, and passes")
    func runningModeCountsTheWarning() async throws {
        // Given: a plain test run.
        let run = Self.invocation(mode: .buildAndTest)
        let letThrough = LetThroughWarnings()

        // When: its printed pass reads the line.
        let printed = try await Self.runXcsift(run.xcsiftArguments,
                                               through: run.xcsiftLineFilter(recordingIn: letThrough),
                                               lines: [Self.traitSetLine],
                                               marker: "** TEST SUCCEEDED **")

        // Then: xcsift reads it as one warning, and armador lets nothing through.
        #expect(printed.exitCode == 0, "\(printed.output)")
        #expect(printed.output.contains("warnings: 1"), "\(printed.output)")
        #expect(letThrough.lines.isEmpty)
    }
}
