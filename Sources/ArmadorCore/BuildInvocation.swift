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
    /// build on every warning line, an actool warning included.
    public static let xcsiftArguments = ["-w", "-W", "-E", "-f", "toon", "-q"]

    /// Tuist's own options, placed after the action as on the test side
    /// (``TestInvocation/tuistOptions``): `--verbose` makes Tuist print xcodebuild's lines verbatim
    /// instead of through its formatter, which drops actool's warning line and switches to a GitHub
    /// renderer on CI. Tuist's own debug lines that follow are kept out of xcsift by
    /// ``XcodebuildOutputBoundary``. See `specs/build-and-commands.md` § On `armador build`, `run` and
    /// `shot`.
    public static let tuistOptions = ["--verbose"]

    public let scheme: String
    public let destination: String
    public let workspace: URL

    /// The xcodebuild arguments, action first — what `--xcodebuild direct` launches as-is and
    /// ``tuistArguments`` wraps. `-workspace` is explicit because auto-detection aborts when a stray
    /// `Manifests.xcworkspace` from `tuist edit` is present. No `-derivedDataPath`: the workspace's own
    /// DerivedData is the one ``AppLocator``'s `-showBuildSettings` query reads, whichever route built it.
    public var xcodebuildArguments: [String] {
        [
            "build",
            "-scheme", scheme,
            "-destination", destination,
            "-workspace", workspace.path
        ]
    }

    /// Arguments for `tuist` (the default route, `via-tuist`): `xcodebuild <action>`, ``tuistOptions``, then
    /// the rest of ``xcodebuildArguments`` unchanged — the shape of ``TestInvocation/tuistArguments``.
    public var tuistArguments: [String] {
        let xcodebuild = xcodebuildArguments
        return ["xcodebuild"] + xcodebuild.prefix(1) + Self.tuistOptions + xcodebuild.dropFirst()
    }

    public init(scheme: String, destination: String, workspace: URL) {
        self.scheme = scheme
        self.destination = destination
        self.workspace = workspace
    }
}
