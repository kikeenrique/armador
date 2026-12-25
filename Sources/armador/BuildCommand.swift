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

    @Argument(help: "Platform to build for: ios | macos | visionos | watchos | tvos.")
    var platform: Platform

    @Argument(help: "Scheme to build (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    /// How the build reaches xcodebuild (`XcodebuildRoute`) — `via-tuist` unless typed
    /// (`XcodebuildRoute.buildDefault`).
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.buildHelp)
    var route: XcodebuildRoute = .buildDefault

    /// CI's warning gate: an incremental build prints no warning for a file it does not recompile, so a
    /// re-run over an unchanged file would be green (`XcodebuildClean`).
    @Flag(name: .customLong("clean"),
          help: "Clean the workspace's targets for the destination first, so every warning is printed again.")
    var clean: Bool = false

    /// The device-slice check: `generic/platform=<OS>` (`BuildDestination.genericDeviceDestination(for:)`).
    @Flag(name: .customLong("generic-device"),
          help: """
          Build for any device of the platform (generic/platform=<OS>) instead of the checkout's simulator; \
          no simulator is resolved or booted. ios, visionos, watchos and tvos; refused for macos.
          """)
    var genericDevice: Bool = false

    /// Signing as `armador archive` signs (`AutomaticProvisioning`).
    @Flag(name: .customLong("allow-provisioning-updates"),
          help: """
          Pass -allowProvisioningUpdates with automatic signing for the team, as archive does: \
          DEVELOPMENT_TEAM, else the developer's armador file.
          """)
    var allowProvisioningUpdates: Bool = false

    @Option(name: .customLong("configuration"),
            help: """
            Build configuration (-configuration <name>; default: the scheme's). Each configuration builds \
            into its own products folder in Xcode's layout, so two variants coexist with no build folder \
            of their own.
            """)
    var buildConfiguration: String?

    @Flag(name: .customLong("print-products-dir"),
          help: """
          After a green build, print the built products directory as the last line on standard output, \
          read with the build's destination, configuration and build settings.
          """)
    var printProductsDir: Bool = false

    @Argument(parsing: .postTerminator,
              help: """
              Build settings after --, each KEY=VALUE, appended to the xcodebuild line. Anything else, and a \
              setting that moves the build folder (SYMROOT, OBJROOT, BUILD_DIR, BUILD_ROOT, \
              CONFIGURATION_BUILD_DIR), is refused with exit 64.
              """)
    var buildSettings: [String] = []

    /// Refuses, in one line and with exit 64, `--generic-device` on macOS and an argument after `--`
    /// that is not an accepted build setting, before any simulator or build work.
    func validate() throws {
        try platform.requireDeclared(scheme: scheme)
        var refusal = BuildSettingArguments.refusal(arguments: buildSettings)
        if genericDevice, refusal == nil {
            do {
                _ = try BuildDestination.genericDeviceDestination(for: platform)
            } catch {
                refusal = error.description
            }
        }
        if let refusal {
            ArmadorLog.diagnostics.error("✗ \(refusal)")
            throw ExitCode(64)
        }
    }

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        // The build and the `simctl` behind the destination run under the one pinned Xcode.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let destination = try await destination(environment: environment)
        // The team stops the command here, before anything builds, when none is set.
        let teamID = allowProvisioningUpdates ? try ReleaseConfig.teamID() : nil
        let invocation = BuildInvocation(
            scheme: scheme,
            destination: destination,
            workspace: WorkspaceLocation.workspace(in: layout.root),
            configuration: buildConfiguration,
            provisioningTeamID: teamID,
            buildSettings: buildSettings
        )

        if clean {
            try await XcodebuildClean(workspace: invocation.workspace,
                                      destination: destination,
                                      configuration: buildConfiguration).run()
        }
        try await route.buildLaunch(for: invocation).run()
        ArmadorLog.output.info("✓ build OK: \(platform.rawValue) \(scheme)")
        if printProductsDir {
            let directory = try await AppLocator.builtProductsDirectory(for: invocation,
                                                                        developerDirectory: developerDirectory)
            // Raw, with no status stamp: a task reads this line as a path.
            print(directory)
        }
    }

    /// Any device of the platform with `--generic-device`; otherwise this worktree's own device, by UDID,
    /// since a name-based destination is ambiguous once two devices share the name.
    private func destination(environment: [String: String]) async throws -> String {
        if genericDevice {
            return try BuildDestination.genericDeviceDestination(for: platform)
        }
        return try await SimulatorEnsure.destination(for: platform, environment: environment).destination
    }
}
