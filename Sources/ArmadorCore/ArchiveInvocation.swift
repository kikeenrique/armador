//
//  ArchiveInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `armador archive` archives into one type-agnostic `.xcarchive` (ADR-0002, phase 1a): scheme,
/// destination, workspace, archive path, signing team and the versions stamped as build settings.
/// ``XcodebuildRoute/archiveCommand(for:)`` picks the program.
public struct ArchiveInvocation: Sendable {
    public let scheme: String
    public let destination: String
    public let workspace: URL
    public let archivePath: URL
    /// The signing team — `DEVELOPMENT_TEAM` from the environment, else the developer's armador file
    /// (never a literal); `archive` resolves it through ``DeveloperConfig/team(environment:file:app:)``,
    /// which throws when none is set, before building this, so the invocation itself passes whatever it
    /// is given.
    public let teamID: String
    /// `CURRENT_PROJECT_VERSION`.
    public let build: String
    /// `MARKETING_VERSION`.
    public let marketing: String

    /// The xcodebuild arguments, action first — what `--xcodebuild direct` launches as-is and
    /// ``tuistArguments`` wraps. The signing arguments are ``AutomaticProvisioning``'s, shared with
    /// `armador build --allow-provisioning-updates`.
    public var xcodebuildArguments: [String] {
        [
            "archive",
            "-scheme", scheme,
            "-destination", destination,
            "-workspace", workspace.path,
            "-archivePath", archivePath.path
        ]
            + AutomaticProvisioning.arguments(teamID: teamID)
            + [
                "CURRENT_PROJECT_VERSION=\(build)",
                "MARKETING_VERSION=\(marketing)"
            ]
    }

    /// Arguments for `tuist` (the default route): `xcodebuild`, then ``xcodebuildArguments`` unchanged.
    public var tuistArguments: [String] {
        ["xcodebuild"] + xcodebuildArguments
    }

    public init(scheme: String,
                destination: String,
                workspace: URL,
                archivePath: URL,
                teamID: String,
                build: String,
                marketing: String) {
        self.scheme = scheme
        self.destination = destination
        self.workspace = workspace
        self.archivePath = archivePath
        self.teamID = teamID
        self.build = build
        self.marketing = marketing
    }
}
