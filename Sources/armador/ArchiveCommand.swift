//
//  ArchiveCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Release phase 1a (ADR-0002): archives one platform, distribution-type-agnostic.
///
/// The build number is stamped through the `CURRENT_PROJECT_VERSION` / `MARKETING_VERSION` build
/// settings, so no file is mutated (specs/build-and-commands.md § On `armador archive` and
/// `armador release-all`).
struct ArchiveCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "archive",
        abstract: "Archive one platform (type-agnostic .xcarchive)."
    )

    @Argument(help: "Platform to archive: ios | macos | visionos | tvos.")
    var platform: Platform

    @Option(name: .long, help: "Marketing MICRO counter (default 100).")
    var micro: Int = ReleaseConfig.defaultMicro

    @Option(
        name: .long,
        help: "Pin the build number (default: computed UTC YYMMDDHHMM). Reuse one value across a tag's archives."
    )
    var build: String?

    @Option(name: .long, help: "Pin the marketing version, e.g. a release tag's (default: computed YYYY.MM.MICRO).")
    var marketing: String?

    /// How xcodebuild is reached (`XcodebuildRoute`) — `via-tuist` unless typed
    /// (`XcodebuildRoute.archiveDefault`).
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.archiveHelp)
    var route: XcodebuildRoute = .archiveDefault

    func validate() throws {
        try platform.requireReleaseSupport(by: "archive")
        try platform.requireDeclared()
    }

    func run() async throws {
        try await archive(stamping: .command(marketingGiven: marketing != nil, buildGiven: build != nil),
                          layout: .fromEnvironment())
    }

    /// The archive itself, into `layout`. `origin` says where the version comes from, and so whether
    /// `release-all` runs this: alone, it ends with what is to be said of the app's archive audit
    /// (`ReleaseHook.pendingAuditLine(platform:audit:fromReleaseAll:)`).
    func archive(stamping origin: ReleaseVersionOrigin, layout: ReleaseLayout) async throws {
        guard let destination = platform.archiveDestination else {
            throw ValidationError(PlatformSupportError(platform: platform, command: "archive").description)
        }
        try await XcodePinGate.require()
        let teamID = try ReleaseConfig.teamID()
        let resolved = ReleaseVersion.resolve(micro: micro, buildOverride: build)
        let version = ReleaseVersion(marketing: marketing ?? resolved.marketing, build: resolved.build)
        let archiveURL = layout.archiveURL(platform, version: version)
        ArmadorLog.output.info("\(origin.stampLine(version))")

        // The Organizer's dated folder, so the build appears in Xcode's Organizer (a trial's stays in its
        // own folder); the build folder holds the VersionState record the later phases read.
        try FileManager.default.createDirectory(at: archiveURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        // Re-archiving the same build number overwrites its own prior archive rather than erroring.
        try? FileManager.default.removeItem(at: archiveURL)

        let invocation = ArchiveInvocation(
            scheme: ReleaseConfig.scheme,
            destination: destination,
            workspace: WorkspaceLocation.workspace(in: layout.root),
            archivePath: archiveURL,
            teamID: teamID,
            build: version.build,
            marketing: version.marketing
        )
        let launch = route.archiveCommand(for: invocation)
        try await Shell.run(launch.program, launch.arguments)

        // The stamped version and the commit built from, so `retain` reports what shipped and pins the
        // tag to the build commit even after `HEAD` moves on.
        let commit = try await Shell.run("git", ["rev-parse", "HEAD"], echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        try VersionState.write(version, commit: commit, layout: layout)

        ArmadorLog.output.info("✓ archived \(platform.rawValue): \(version.marketing) (\(version.build)) → \(archiveURL.path)")
        let audit = try ReleaseHook(task: ReleaseHook.archiveAuditTask, tasks: FactsAccess.require().tasks)
        if let line = ReleaseHook.pendingAuditLine(platform: platform, audit: audit, fromReleaseAll: origin.isReleaseAll) {
            ArmadorLog.output.info("\(line)")
        }
    }
}
