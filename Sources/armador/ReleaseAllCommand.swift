//
//  ReleaseAllCommand.swift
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

/// A whole release from its pushed tag (`armador tag` first).
///
/// It only chains the commands that each do one job — per platform `archive` (then the app's archive
/// audit, if it has one), `export`, `validate`; then `retain` (the GitHub Release, before the upload so
/// the bytes are kept even if the upload fails) and `upload-all`. Each can also be run by itself to
/// redo one step. The version comes from the tag, so every platform shares one build number.
struct ReleaseAllCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "release-all",
        abstract: "Release the pushed tag: archive + export + validate per platform, GitHub Release, upload."
    )

    @Argument(help: "Release tag (default: the one `armador tag` recorded).")
    var tagOverride: String?

    @Option(name: .long, help: "Comma-separated platforms (default: the default scheme's).")
    var platforms: String?

    /// How every platform's archive reaches xcodebuild — forwarded to each `armador archive` run.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.archiveHelp)
    var route: XcodebuildRoute = .archiveDefault

    @Flag(name: .long, help: "Skip altool validation (e.g. before the App Store Connect app record exists).")
    var skipValidate = false

    @Flag(name: .long, help: "Stop after the GitHub Release; upload later with `mise run upload-all`.")
    var noUpload = false

    @Flag(name: .long, help: UploadCheck.skipHelp)
    var skipUploadCheck = false

    /// Parses the comma-separated `--platforms` list (the app's platforms when absent), refusing one the
    /// app does not ship on, its error as a `ValidationError`. Shared with `upload-all`.
    static func parsePlatforms(_ raw: String?) throws -> [Platform] {
        do {
            let context = try FactsAccess.require()
            return try AppPlatforms.requested(raw, scheme: context.name, declared: context.platforms)
        } catch let error as PlatformListError {
            throw ValidationError(error.description)
        } catch let error as AppPlatformsError {
            throw ValidationError(error.description)
        }
    }

    func run() async throws {
        let targets = try Self.parsePlatforms(platforms)
        // Each archive and export checks the pinned Xcode too; checked here first so a mismatch stops
        // the release before the gate asks GitHub anything.
        try await XcodePinGate.require()
        // Each archive and export checks the team too; checked here as well so a missing one stops the
        // release before the gate asks GitHub anything and before staged artifacts are cleared.
        _ = try ReleaseConfig.teamID()
        let layout = ReleaseLayout.fromEnvironment()
        guard let tag = tagOverride ?? VersionState.read(layout)?.tag, let version = ReleaseVersion(tag: tag) else {
            throw ValidationError("No release tag: start with `mise run release-tag`, push it, then run this.")
        }
        let platformList = targets.map(\.rawValue).joined(separator: ",")
        ArmadorLog.output.info("▶︎ release-all \(version.marketing) (\(version.build)) → \(platformList)")
        try await ReleaseGit.requireReleasable(tag: tag)

        // Another platform's artifact from this same build survives (per-platform runs); anything
        // staged under another build is cleared so retain and upload-all cannot pick it up.
        for (platform, type) in StagedArtifact.toClear(for: targets, build: version.build, layout: layout) {
            StagedArtifact.remove(platform, type, layout: layout)
        }

        let audit = try ReleaseHook(task: ReleaseHook.archiveAuditTask, tasks: FactsAccess.require().tasks)
        for platform in targets {
            ArmadorLog.output.info("\n── \(platform.rawValue) ──")
            let archiveArguments = [
                platform.rawValue,
                "--build", version.build,
                "--marketing", version.marketing,
                "--xcodebuild=\(route.rawValue)"
            ]
            try await ArchiveCommand.parse(archiveArguments).archive(fromReleaseAll: true)
            // Straight after the archive: an audit may read intermediates the next archive replaces.
            if let audit {
                let environment = ReleaseHookEnvironment.archiveAudit(archive: layout.archiveURL(platform, version: version),
                                                                      platform: platform,
                                                                      scheme: ReleaseConfig.scheme,
                                                                      version: version)
                try await Shell.run("mise", audit.miseArguments(appending: [platform.rawValue]), environment: environment)
                ArmadorLog.output.info("✓ audited \(platform.rawValue) (\(audit.task))")
            }
            // App Store only: ad-hoc and development are single-platform exports, not a release.
            try await ExportCommand.parse([platform.rawValue, DistributionType.appStore.rawValue]).run()
            if !skipValidate {
                try await ValidateCommand.parse([platform.rawValue]).run()
            }
        }

        ArmadorLog.output.info("\n── GitHub Release ──")
        try await RetainCommand.parse([tag]).run()

        if noUpload {
            ArmadorLog.output.info("""

            ✓ release-all \(tag): built and on GitHub, NOT uploaded.
              Next: mise run upload-all --platforms \(platformList)
            """)
            return
        }
        ArmadorLog.output.info("\n── upload ──")
        let uploadArguments = ["--platforms", platformList] + (skipUploadCheck ? ["--skip-upload-check"] : [])
        try await UploadAllCommand.parse(uploadArguments).run()
        ArmadorLog.output.info("""

        ✓ release-all \(tag): built, on GitHub and uploaded.
          Check processing: mise run status <platform>
        """)
    }
}
