//
//  BuildInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador build` invocation (ADR-0022, replacing mise/tasks/build{,-macos,-visionos}): builds
//  <scheme> for a platform's canonical destination through `tuist xcodebuild build`, piped into
//  `xcsift` for structured output. Destinations stay the mise `[env]` single source of truth
//  (DEST_IOS / DEST_MACOS / DEST_VISIONOS in mise.toml) — this type only assembles arguments, so it is
//  pure and unit-testable.
//

import Foundation
import ReleaseCore

public struct BuildInvocation: Sendable {
    /// The xcsift flags every build/run/shot task uses verbatim (`-q` is silent on success, so a clean
    /// build prints nothing and the caller's "✓ …" line is the only output).
    public static let xcsiftArguments = ["--xcbeautify", "-w", "-W", "-E", "-f", "toon", "-q"]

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
}
