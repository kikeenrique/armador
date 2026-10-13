//
//  BuildInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador build` invocation (ADR-0022, replacing mise/tasks/build{,-macos,-visionos}): builds
//  <scheme> for a platform's canonical destination through `tuist xcodebuild build`, piped into
//  `xcsift` for structured output. The destination comes from ``BuildDestination`` (a simulator's
//  resolved UDID, or DEST_MACOS from mise `[env]`) — this type only assembles arguments, so it is
//  pure and unit-testable.
//

import Foundation
import ReleaseCore

public struct BuildInvocation: Sendable {
    /// The xcsift flags every build/run/shot task uses verbatim (`-q` is silent on success, so a clean
    /// build prints nothing and the caller's "✓ …" line is the only output).
    ///
    /// `--xcbeautify` is right HERE and wrong on the test path (TC-82): `tuist xcodebuild build` runs
    /// every xcodebuild line through Tuist's xcbeautify formatter unless `--verbose` is passed, so xcsift
    /// reads xcbeautify-formatted input. ``TestInvocation/xcsiftArguments`` reads armador's raw tee.
    public static let xcsiftArguments = ["--xcbeautify", "-w", "-W", "-E", "-f", "toon", "-q"]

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

    /// Arguments for `tuist` — mirrors the shell `xc_build`, with the workspace pinned explicitly on
    /// every platform (without `-workspace`, xcodebuild auto-detects and aborts if a stray
    /// `Manifests.xcworkspace` from `tuist edit` is lying around).
    public var tuistArguments: [String] {
        [
            "xcodebuild", "build",
            "-scheme", scheme,
            "-destination", destination,
            "-workspace", workspace.path
        ]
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
