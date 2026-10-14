//
//  BuildInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador build` invocation (ADR-0022, replacing mise/tasks/build{,-macos,-visionos}): builds
//  <scheme> for a platform's canonical destination through `tuist xcodebuild build` (the default) or
//  `xcodebuild build` directly (`--xcodebuild direct` — ``XcodebuildRoute/buildLaunch(for:)``),
//  piped into `xcsift` for structured output. The destination comes from ``BuildDestination`` (a simulator's
//  resolved UDID, or DEST_MACOS from mise `[env]`) — this type only assembles arguments, so it is
//  pure and unit-testable.
//

import Foundation

public struct BuildInvocation: Sendable {
    /// The xcsift flags of a build/run/shot on either `--xcodebuild` route (`-q` is silent on success, so a
    /// clean build prints nothing and the caller's "✓ …" line is the only output).
    ///
    /// No `--xcbeautify` (TC-82's rule — the flag is right only for input that really is
    /// xcbeautify-formatted): direct `xcodebuild build` output is raw, and so is `tuist xcodebuild build
    /// --verbose`'s (``tuistOptions``). `-W` promotes every warning line xcsift parses to a failure — an
    /// actool warning included, on both routes (TC-157, measured).
    public static let xcsiftArguments = ["-w", "-W", "-E", "-f", "toon", "-q"]

    /// Tuist's own options, placed after the action as on the test side
    /// (``TestInvocation/tuistOptions``): `--verbose`, so Tuist prints every xcodebuild line verbatim
    /// instead of formatting it through its embedded xcbeautify. That formatter is what dropped actool's
    /// warning line (TC-157) and what switched to a GitHub renderer on `GITHUB_ACTIONS` (TC-103) — so with
    /// `--verbose` the producer needs no environment of its own. The price is Tuist's debug lines on the
    /// same stream after xcodebuild exits, which ``XcodebuildOutputBoundary`` keeps out of xcsift.
    public static let tuistOptions = ["--verbose"]

    public let scheme: String
    public let destination: String
    public let workspace: URL

    /// The xcodebuild arguments, action first — what `--xcodebuild direct` launches as-is and
    /// ``tuistArguments`` wraps. The workspace is pinned explicitly on every platform (without
    /// `-workspace`, xcodebuild auto-detects and aborts if a stray `Manifests.xcworkspace` from
    /// `tuist edit` is lying around). No `-derivedDataPath`: the workspace's own DerivedData folder is the
    /// one `AppLocator`'s `-showBuildSettings` query reads, whichever route built it.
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
