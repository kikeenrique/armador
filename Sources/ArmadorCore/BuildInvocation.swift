//
//  BuildInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador build` invocation (ADR-0022, replacing mise/tasks/build{,-macos,-visionos}): builds
//  <scheme> for a platform's canonical destination through `tuist xcodebuild build` (the default) or
//  `xcodebuild build` directly (`--xcodebuild direct` — ``XcodebuildRoute/buildLaunch(for:environment:)``),
//  piped into `xcsift` for structured output. The destination comes from ``BuildDestination`` (a simulator's
//  resolved UDID, or DEST_MACOS from mise `[env]`) — this type only assembles arguments, so it is
//  pure and unit-testable.
//

import Foundation
import ReleaseCore

public struct BuildInvocation: Sendable {
    /// The xcsift flags of a build/run/shot through the default `--xcodebuild via-tuist` (`-q` is silent
    /// on success, so a clean build prints nothing and the caller's "✓ …" line is the only output).
    /// ``rawXcsiftArguments`` is the `--xcodebuild direct` set.
    ///
    /// `--xcbeautify` is right HERE and wrong on the test path (TC-82): `tuist xcodebuild build` runs
    /// every xcodebuild line through Tuist's xcbeautify formatter unless `--verbose` is passed, so xcsift
    /// reads xcbeautify-formatted input. ``TestInvocation/xcsiftArguments`` reads armador's raw tee.
    public static let xcsiftArguments = ["--xcbeautify", "-w", "-W", "-E", "-f", "toon", "-q"]

    /// The xcsift flags for the `--xcodebuild direct` build: ``xcsiftArguments`` without `--xcbeautify`,
    /// because direct `xcodebuild build` output is raw (TC-82's rule — the flag is right only for input that
    /// really is xcbeautify-formatted). `-W` still promotes every warning line xcsift parses to a failure
    /// (an actool warning included — TC-157, measured).
    public static let rawXcsiftArguments = ["-w", "-W", "-E", "-f", "toon", "-q"]

    /// The variables the `tuist xcodebuild build` PRODUCER runs without (TC-103): `GITHUB_ACTIONS` only.
    ///
    /// Tuist 4.207.0's `Formatter.renderer(for:)` picks xcbeautify's GitHub Actions renderer whenever
    /// `GITHUB_ACTIONS` is truthy (`1`/`true`/`TRUE`/`yes`/`YES` — GitHub's runner sets `true`), and
    /// that renderer prints a warning as `::warning file=…,line=…,col=…::<reason>`, which xcsift's
    /// `--xcbeautify` mode does not parse: on GitHub a warning-only build read `status: success`, exit 0,
    /// and the `-W` zero-warnings policy was silently off (measured on a scratch project; the terminal
    /// renderer's `[!]` form of the same warning exits 1). Without the variable Tuist always renders for
    /// the terminal, the form `--xcbeautify` was written for — so both CI services and a laptop feed
    /// xcsift the same text.
    ///
    /// REMOVED, not set to `false`: Tuist's `CIController` names the CI provider "GitHub" on
    /// `GITHUB_ACTIONS != nil`, so any value would keep that half. The cost is exactly that: this one
    /// build's Tuist insights lose the GitHub provider/run attribution. `isCI` itself survives (it reads
    /// `GITHUB_RUN_ID`), and the server auth here is `TUIST_TOKEN`, which this does not touch. Only this
    /// producer is affected — `tuist generate`/`cache`/`inspect` and the xcsift consumer keep the
    /// variable, and so xcsift's own `::error` annotations on GitHub are unchanged.
    public static let producerRemovedVariables: Set<String> = ["GITHUB_ACTIONS"]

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

    /// Arguments for `tuist` (the default route, `via-tuist`) — `xcodebuild` and then ``xcodebuildArguments``
    /// unchanged; mirrors the shell `xc_build` it replaced.
    public var tuistArguments: [String] {
        ["xcodebuild"] + xcodebuildArguments
    }

    public init(scheme: String, destination: String, workspace: URL) {
        self.scheme = scheme
        self.destination = destination
        self.workspace = workspace
    }

    /// The environment the `tuist xcodebuild build` producer runs with: `environment` minus
    /// ``producerRemovedVariables``.
    public static func producerEnvironment(from environment: [String: String]) -> [String: String] {
        EnvironmentVariables.removing(producerRemovedVariables, from: environment)
    }
}
