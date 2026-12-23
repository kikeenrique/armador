//
//  BuildInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The `armador build` arguments for one scheme and destination, on either `--xcodebuild` route
/// (``XcodebuildRoute/buildLaunch(for:)``); the destination comes from ``BuildDestination``.
public struct BuildInvocation: Sendable {
    /// The xcsift flags of a build, run or shot on either route; `-q` keeps a clean build silent, so
    /// the caller's `✓` line is the only output.
    ///
    /// No `--xcbeautify`: both routes feed xcsift raw xcodebuild output, and `-W` then fails the
    /// build on every warning line it reads, an actool warning included; the one it never reads is
    /// ``AssetCatalogTraitSetWarning``.
    public static let xcsiftArguments = ["-w", "-W", "-E", "-f", "toon", "-q"]

    /// Tuist's own options, placed after the action as on the test side
    /// (``TestInvocation/tuistOptions``): `--verbose` makes Tuist print xcodebuild's lines verbatim
    /// instead of through its formatter, which drops actool's warning line and switches to a GitHub
    /// renderer on CI. Tuist's own debug lines that follow are kept out of xcsift by
    /// ``XcodebuildOutputBoundary``. See `specs/build-and-commands.md` § On `armador build`, `run` and
    /// `shot`.
    public static let tuistOptions = ["--verbose"]

    /// The scheme built.
    public let scheme: String
    /// The `-destination`: the checkout's simulator or the Mac (``BuildDestination``), or any device of
    /// the platform (``BuildDestination/genericDeviceDestination(for:)``).
    public let destination: String
    /// The generated workspace, named explicitly.
    public let workspace: URL
    /// The build configuration (`--configuration`), or nil for the scheme's own.
    public let configuration: String?
    /// The signing team when the build may create or renew its profiles (`--allow-provisioning-updates`),
    /// or nil for a build that signs as the project says.
    public let provisioningTeamID: String?
    /// `KEY=VALUE` build settings typed after `--`, already accepted by ``BuildSettingArguments``.
    public let buildSettings: [String]

    /// `-configuration <name>`, or nothing for the scheme's own configuration. Each configuration builds
    /// into its own products folder in Xcode's layout (`Build/Products/<configuration>-<platform>`), so
    /// two variants coexist with no build directory of their own.
    public var configurationArguments: [String] {
        configuration.map { ["-configuration", $0] } ?? []
    }

    /// The xcodebuild arguments, action first — what `--xcodebuild direct` launches as-is and
    /// ``tuistArguments`` wraps. `-workspace` is explicit because auto-detection aborts when a stray
    /// `Manifests.xcworkspace` from `tuist edit` is present. No `-derivedDataPath`: the workspace's own
    /// DerivedData is the one ``AppLocator``'s `-showBuildSettings` query reads, whichever route built it.
    /// The typed build settings come last, after the signing ones.
    public var xcodebuildArguments: [String] {
        [
            "build",
            "-scheme", scheme,
            "-destination", destination,
            "-workspace", workspace.path
        ]
            + configurationArguments
            + (provisioningTeamID.map { AutomaticProvisioning.arguments(teamID: $0) } ?? [])
            + buildSettings
    }

    /// Arguments for `tuist` (the default route, `via-tuist`): `xcodebuild <action>`, ``tuistOptions``, then
    /// the rest of ``xcodebuildArguments`` unchanged — the shape of ``TestInvocation/tuistArguments``.
    public var tuistArguments: [String] {
        let xcodebuild = xcodebuildArguments
        return ["xcodebuild"] + xcodebuild.prefix(1) + Self.tuistOptions + xcodebuild.dropFirst()
    }

    /// An invocation; `run` and `shot` pass only the first three, so their build is the scheme's own.
    public init(scheme: String,
                destination: String,
                workspace: URL,
                configuration: String? = nil,
                provisioningTeamID: String? = nil,
                buildSettings: [String] = []) {
        self.scheme = scheme
        self.destination = destination
        self.workspace = workspace
        self.configuration = configuration
        self.provisioningTeamID = provisioningTeamID
        self.buildSettings = buildSettings
    }
}
