//
//  ArchiveCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Phase 1a (ADR-0020): archive one platform once, distribution-type-agnostic. The computed date-time
//  build number is stamped here via `CURRENT_PROJECT_VERSION` / `MARKETING_VERSION` build settings
//  (`manageAppVersionAndBuildNumber=false` keeps ASC from overwriting it) — no file is mutated, so the
//  run is stateless. Goes through `tuist xcodebuild archive`, matching `mise run build`'s toolchain.
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

struct ArchiveCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "archive",
        abstract: "Archive one platform (type-agnostic .xcarchive)."
    )

    @Argument(help: "Platform to archive: ios | macos | visionos.")
    var platform: Platform

    @Option(name: .long, help: "Marketing MICRO counter (default 100).")
    var micro: Int = ReleaseConfig.defaultMicro

    @Option(
        name: .long,
        help: "Pin the build number (default: computed UTC YYMMDDHHMM). Reuse one value across a tag's archives."
    )
    var build: String?

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let version = ReleaseVersion.resolve(micro: micro, buildOverride: build)
        let archiveURL = layout.archiveURL(platform, version: version)

        // Archive into the Organizer's dated folder (so the build appears in Xcode → Organizer), and
        // keep build/ around for the ephemeral VersionState record the later phases read.
        try FileManager.default.createDirectory(at: archiveURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        // Re-archiving the same build number overwrites its own prior archive rather than erroring.
        try? FileManager.default.removeItem(at: archiveURL)

        try await Shell.run("tuist", [
            "xcodebuild", "archive",
            "-scheme", ReleaseConfig.scheme,
            "-destination", platform.archiveDestination,
            "-workspace", layout.root.appendingPathComponent(ReleaseConfig.workspaceName).path,
            "-archivePath", archiveURL.path,
            "-allowProvisioningUpdates",
            "CODE_SIGN_STYLE=Automatic",
            "DEVELOPMENT_TEAM=\(ReleaseConfig.teamID)",
            "CURRENT_PROJECT_VERSION=\(version.build)",
            "MARKETING_VERSION=\(version.marketing)"
        ])

        // Record the stamped version AND the commit built from, so `retain` reports exactly what shipped
        // (not a drifted recompute) and pins the tag to the build commit even if `HEAD` moves on after.
        let commit = try await Shell.run("git", ["rev-parse", "HEAD"], echo: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        try VersionState.write(version, commit: commit, layout: layout)

        ArmadorLog.output.info("✓ archived \(platform.rawValue): \(version.marketing) (\(version.build)) → \(archiveURL.path)")
    }
}
