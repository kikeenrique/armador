//
//  XcodebuildRouteArchiveTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador archive --xcodebuild via-tuist|direct` (`ArchiveInvocation`, `XcodebuildRoute+Archive.swift`):
//  the default is the `tuist xcodebuild archive …` argv `ArchiveCommand` wrote inline before the option
//  existed, byte for byte; `direct` launches the same arguments through xcodebuild itself. A source-level
//  check pins that `armador release-all` forwards its route to every archive it runs.
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcodebuildRoute — armador archive's program and argv")
struct XcodebuildRouteArchiveTests {
    private static let invocation = ArchiveInvocation(
        scheme: "ExampleApp",
        destination: "generic/platform=iOS",
        workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
        archivePath: URL(fileURLWithPath: "/archives/2026-10-14/ExampleApp-ios-2610141200.xcarchive"),
        teamID: "<team_id>",
        build: "2610141200",
        marketing: "1.0.100"
    )

    @Test("the archive default is via-tuist, with exactly the argv archive ran before the option")
    func defaultIsViaTuistUnchanged() {
        // Given: the route an archive gets without `--xcodebuild`.
        let route = XcodebuildRoute.archiveDefault

        // When: its command is built.
        let command = route.archiveCommand(for: Self.invocation)

        // Then: `tuist xcodebuild archive …`, every argument in the pre-option order.
        #expect(route == .viaTuist)
        #expect(command.program == "tuist")
        #expect(command.arguments == [
            "xcodebuild", "archive",
            "-scheme", "ExampleApp",
            "-destination", "generic/platform=iOS",
            "-workspace", "/repo/ExampleApp.xcworkspace",
            "-archivePath", "/archives/2026-10-14/ExampleApp-ios-2610141200.xcarchive",
            "-allowProvisioningUpdates",
            "CODE_SIGN_STYLE=Automatic",
            "DEVELOPMENT_TEAM=<team_id>",
            "CURRENT_PROJECT_VERSION=2610141200",
            "MARKETING_VERSION=1.0.100"
        ])
    }

    @Test("direct launches xcodebuild itself with the same arguments, action first")
    func directIsTheSameArguments() {
        // Given: `--xcodebuild direct`.
        let route = XcodebuildRoute.direct

        // When: its command is built.
        let command = route.archiveCommand(for: Self.invocation)

        // Then: `xcodebuild archive …` — the via-tuist argv minus its leading `xcodebuild`.
        #expect(command.program == "xcodebuild")
        #expect(command.arguments == Self.invocation.xcodebuildArguments)
        #expect(command.arguments == Array(Self.invocation.tuistArguments.dropFirst()))
        #expect(command.arguments.first == "archive")
    }

    @Test("an empty signing team stays an empty DEVELOPMENT_TEAM setting, as before")
    func emptyTeamIsKept() {
        // Given: an archive on a machine whose `.env.local` sets no team.
        let invocation = ArchiveInvocation(scheme: "ExampleApp",
                                           destination: "generic/platform=macOS",
                                           workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
                                           archivePath: URL(fileURLWithPath: "/a.xcarchive"),
                                           teamID: "",
                                           build: "1",
                                           marketing: "1.0.1")

        // When / Then: the setting is still passed, empty — the inline argv did the same.
        #expect(invocation.xcodebuildArguments.contains("DEVELOPMENT_TEAM="))
    }

    @Test("armador archive launches through its route, and release-all forwards its route to each archive")
    func archiveAndReleaseAllUseTheRoute() throws {
        // Given: the `armador` target's sources, climbed from this file.
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .appendingPathComponent("Sources/armador")
        func text(_ name: String) throws -> String {
            try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
        }

        // When: the two commands are read.
        let archive = try text("ArchiveCommand.swift")
        let releaseAll = try text("ReleaseAllCommand.swift")

        // Then: archive composes through `route.archiveCommand(for:)` and names no `"tuist"` literal of its
        // own; release-all passes `--xcodebuild=<its route>` to every `ArchiveCommand.parse`.
        #expect(archive.contains("route.archiveCommand(for:"))
        #expect(!archive.contains("Shell.run(\"tuist\""))
        #expect(releaseAll.contains("\"--xcodebuild=\\(route.rawValue)\""))
    }
}
