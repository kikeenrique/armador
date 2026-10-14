//
//  ArchiveInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador archive` invocation (ADR-0020 phase 1a): the xcodebuild arguments that archive one platform
//  into a type-agnostic `.xcarchive`, stamping the build number and marketing version as build settings.
//  ``XcodebuildRoute/archiveCommand(for:)`` launches them through `tuist xcodebuild archive` (the default)
//  or `xcodebuild archive` directly. Pure, so the argv is unit-testable without a signed archive.
//

import Foundation

/// What `armador archive` archives: scheme, destination, workspace, archive path, signing team, versions.
public struct ArchiveInvocation: Sendable {
    public let scheme: String
    public let destination: String
    public let workspace: URL
    public let archivePath: URL
    /// `DEVELOPMENT_TEAM` — from the untracked `.env.local`, possibly empty (never a literal).
    public let teamID: String
    /// `CURRENT_PROJECT_VERSION`.
    public let build: String
    /// `MARKETING_VERSION`.
    public let marketing: String

    /// The xcodebuild arguments, action first — what `--xcodebuild direct` launches as-is and
    /// ``tuistArguments`` wraps.
    public var xcodebuildArguments: [String] {
        [
            "archive",
            "-scheme", scheme,
            "-destination", destination,
            "-workspace", workspace.path,
            "-archivePath", archivePath.path,
            "-allowProvisioningUpdates",
            "CODE_SIGN_STYLE=Automatic",
            "DEVELOPMENT_TEAM=\(teamID)",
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
