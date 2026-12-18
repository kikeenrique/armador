//
//  XcodebuildClean.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The `xcodebuild clean` that `--clean` runs before `armador build` or a building `armador test`, so
/// the build compiles our targets again and prints every warning again — an incremental build prints none
/// for a file it does not recompile (`specs/build-and-commands.md` § Configuration, *Nor is a warning
/// replayed*).
///
/// It cleans ``scheme``, Tuist's workspace scheme, whose build action holds every target of the
/// workspace, test bundles included. Not the build's own scheme: the tests scheme holds its targets in
/// its test action only, and xcodebuild refuses a clean of it, alone or ahead of `build-for-testing` in
/// the same line ("Supported platforms for the buildables in the current scheme is empty"). Its own
/// process, so the build's log stays build output alone. Always `xcodebuild` directly: a clean compiles
/// nothing, so Tuist has no run to record. The binary cache's prebuilt externals are not targets of the
/// workspace, so they are not cleaned.
public struct XcodebuildClean: Sendable, Equatable {
    /// Tuist's workspace scheme: every target of the workspace in its build action.
    public static let scheme = AppIdentity.workspaceScheme

    public let workspace: URL
    /// The build's destination, which picks the platform whose products are cleaned.
    public let destination: String
    /// The build's configuration (`armador build --configuration`), or nil for the scheme's own: a clean
    /// removes one configuration's products, so it names the one the build compiles.
    public let configuration: String?

    /// The xcodebuild arguments, action first.
    public var arguments: [String] {
        ["clean", "-workspace", workspace.path, "-scheme", Self.scheme, "-destination", destination]
            + (configuration.map { ["-configuration", $0] } ?? [])
    }

    /// The pre-build `▶ clean:` line.
    public var summary: String {
        "xcodebuild clean -scheme \(Self.scheme) — every target of the workspace compiles again"
    }

    public init(workspace: URL, destination: String, configuration: String? = nil) {
        self.workspace = workspace
        self.destination = destination
        self.configuration = configuration
    }
}
