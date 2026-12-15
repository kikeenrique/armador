//
//  BuildCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador build` — the compile-only check, through xcsift under the warning policy
/// (specs/build-and-commands.md § Project & build).
struct BuildCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build",
        abstract: "Build a scheme for one platform's canonical destination (tuist xcodebuild | xcsift, or --xcodebuild direct)."
    )

    @Argument(help: "Platform to build for: ios | macos | visionos | watchos.")
    var platform: Platform

    @Argument(help: "Scheme to build (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    /// How the build reaches xcodebuild (``XcodebuildRoute``) — `via-tuist` unless typed
    /// (``XcodebuildRoute/buildDefault``).
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.buildHelp)
    var route: XcodebuildRoute = .buildDefault

    /// CI's warning gate: an incremental build prints no warning for a file it does not recompile, so a
    /// re-run over an unchanged file would be green (``XcodebuildClean``).
    @Flag(name: .customLong("clean"),
          help: "Clean the workspace's targets for the destination first, so every warning is printed again.")
    var clean: Bool = false

    func validate() throws {
        try platform.requireDeclared(scheme: scheme)
    }

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        // The build and the `simctl` behind the destination run under the one pinned Xcode.
        let (_, environment) = try ToolchainEnvironment.resolve()
        // This worktree's own device, by UDID: a name-based destination is ambiguous once two devices
        // share the name.
        let destination = try await SimulatorEnsure.destination(for: platform, environment: environment).destination
        let invocation = BuildInvocation(
            scheme: scheme,
            destination: destination,
            workspace: WorkspaceLocation.workspace(in: layout.root)
        )

        if clean {
            try await XcodebuildClean(workspace: invocation.workspace, destination: destination).run()
        }
        try await route.buildLaunch(for: invocation).run()
        ArmadorLog.output.info("✓ build OK: \(platform.rawValue) \(scheme)")
    }
}
