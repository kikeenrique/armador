//
//  BuildInvocationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("BuildInvocation")
struct BuildInvocationTests {
    @Test("assembles the tuist xcodebuild arguments: the action, --verbose, then the workspace-pinned rest")
    func tuistArguments() {
        // Given: a scheme, a macOS destination and the repository's workspace.
        let invocation = BuildInvocation(
            scheme: "ModuleCoreKit",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
        )

        // When/Then: --verbose sits right after the action, where the test side puts it, and the
        // arguments pin the workspace explicitly.
        #expect(invocation.tuistArguments == [
            "xcodebuild", "build", "--verbose",
            "-scheme", "ModuleCoreKit",
            "-destination", "platform=macOS,arch=arm64",
            "-workspace", "/repo/ExampleApp.xcworkspace"
        ])
    }

    @Test("xcsift reads raw xcodebuild output on every route: no --xcbeautify, warnings and errors gated")
    func xcsiftArguments() {
        // Given/When/Then: the flags every build, run and shot passes, verbatim.
        #expect(BuildInvocation.xcsiftArguments == ["-w", "-W", "-E", "-f", "toon", "-q"])
        #expect(!BuildInvocation.xcsiftArguments.contains("--xcbeautify"), "both routes feed raw output")
    }

    @Test("a configuration, provisioning updates and typed settings follow the workspace, settings last")
    func configurationProvisioningAndSettings() {
        // Given: a variant build of a macOS target in its own configuration, signing for a team, with a
        // build setting typed after `--`.
        let invocation = BuildInvocation(
            scheme: "ExampleTool",
            destination: "platform=macOS,arch=arm64",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
            configuration: "Release",
            provisioningTeamID: "<team_id>",
            buildSettings: ["EXAMPLE_ENTITLEMENTS=Variant.entitlements"]
        )

        // When: the xcodebuild arguments are composed.
        let arguments = invocation.xcodebuildArguments

        // Then: -configuration, then archive's signing arguments, then the typed setting, so a typed
        // setting has the last word; and still no build folder of its own.
        #expect(arguments == [
            "build",
            "-scheme", "ExampleTool",
            "-destination", "platform=macOS,arch=arm64",
            "-workspace", "/repo/ExampleApp.xcworkspace",
            "-configuration", "Release",
            "-allowProvisioningUpdates", "CODE_SIGN_STYLE=Automatic", "DEVELOPMENT_TEAM=<team_id>",
            "EXAMPLE_ENTITLEMENTS=Variant.entitlements"
        ])
        #expect(!arguments.contains("-derivedDataPath"))
    }

    @Test("without the options the build is the scheme's own: no configuration, no signing, no settings")
    func noOptionsAddNothing() {
        // Given: the invocation `run` and `shot` compose.
        let invocation = BuildInvocation(scheme: "ExampleApp",
                                         destination: "generic/platform=watchOS",
                                         workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"))

        // When/Then: the line ends at the workspace.
        #expect(invocation.configurationArguments.isEmpty)
        #expect(invocation.xcodebuildArguments.last == "/repo/ExampleApp.xcworkspace")
        #expect(!invocation.xcodebuildArguments.contains("-allowProvisioningUpdates"))
    }

    @Test("provisioning updates reuse archive's signing arguments, so build and archive sign alike")
    func provisioningMatchesArchive() {
        // Given: an archive and a build for the same team.
        let workspace = URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
        let archive = ArchiveInvocation(scheme: "ExampleApp",
                                        destination: "generic/platform=iOS",
                                        workspace: workspace,
                                        archivePath: URL(fileURLWithPath: "/archives/ExampleApp.xcarchive"),
                                        teamID: "<team_id>",
                                        build: "1",
                                        marketing: "1.0.0")
        let build = BuildInvocation(scheme: "ExampleApp",
                                    destination: "generic/platform=iOS",
                                    workspace: workspace,
                                    provisioningTeamID: "<team_id>")
        let signing = AutomaticProvisioning.arguments(teamID: "<team_id>")

        // When/Then: both lines carry the one composition, in order.
        #expect(signing == ["-allowProvisioningUpdates", "CODE_SIGN_STYLE=Automatic", "DEVELOPMENT_TEAM=<team_id>"])
        #expect(archive.xcodebuildArguments.contains(signing))
        #expect(build.xcodebuildArguments.suffix(signing.count) == signing[...])

        // Then: the echoed build line hides the team, as it does for the archive.
        let shown = CommandEchoRedaction.redacted(build.xcodebuildArguments, home: nil)
        #expect(shown.contains("DEVELOPMENT_TEAM=\(CommandEchoRedaction.placeholder)"))
        #expect(!shown.contains { $0.contains("<team_id>") })
    }

    @Test("Tuist's only option on the build is --verbose, which bypasses its xcbeautify formatter")
    func tuistOptions() {
        // Given/When/Then: no other Tuist flag rides along.
        #expect(BuildInvocation.tuistOptions == ["--verbose"])
    }
}
