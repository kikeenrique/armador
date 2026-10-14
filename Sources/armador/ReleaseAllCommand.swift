//
//  ReleaseAllCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Coordinated multi-platform release, phases 0–2 (ADR-0020): archive → export → validate for every
//  requested platform, then retain once — "everything but the upload". Splitting the upload into a
//  separate `upload-all` keeps phase 3 (the irreversible, outward-facing push to App Store Connect) a
//  deliberate second step, mirroring the per-platform `retain`-before-`testflight` boundary.
//
//  The whole point of a *single* coordinated release is that all platforms share ONE build number → one
//  tag → one GitHub Release. This command removes that footgun: it resolves the version ONCE and pins
//  that build across every archive, so the caller can't forget `--build` and end up with three separate
//  tags. It orchestrates by driving the existing subcommands (`ArchiveCommand`/`ExportCommand`/… via
//  `parse(_:).run()`), so there is exactly one implementation of each phase.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct ReleaseAllCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "release-all",
        abstract: "Coordinated multi-platform release: archive + export + validate + retain (all but upload)."
    )

    @Option(name: .long, help: "Marketing MICRO counter (default \(ReleaseConfig.defaultMicro)).")
    var micro: Int = ReleaseConfig.defaultMicro

    @Option(
        name: .long,
        help: "Pin the build number shared by every platform (default: computed UTC YYMMDDHHMM, resolved once)."
    )
    var build: String?

    @Option(name: .long, help: "Comma-separated platforms (default: ios,macos,visionos).")
    var platforms: String = Platform.allCases.map(\.rawValue).joined(separator: ",")

    /// How every platform's archive reaches xcodebuild — forwarded to each `armador archive` run.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.archiveHelp)
    var route: XcodebuildRoute = .archiveDefault

    /// Parse the comma-separated `--platforms` list (delegates to `ReleaseCore.Platform.parse`, mapping its
    /// error to a `ValidationError` for clean CLI output). Shared with `upload-all`.
    static func parsePlatforms(_ raw: String) throws -> [Platform] {
        do {
            return try Platform.parse(list: raw)
        } catch let error as PlatformListError {
            throw ValidationError(error.description)
        }
    }

    /// Remove every staged app-store artifact + per-platform dSYM zip from build/ so `retain` bundles only
    /// what this coordinated run produces (it scans build/ across all platforms). Only touches regenerated
    /// files in the gitignored build/ dir.
    private static func clearStagedArtifacts(_ layout: ReleaseLayout) throws {
        let fileManager = FileManager.default
        for platform in Platform.allCases {
            try? fileManager.removeItem(at: layout.dSYMsZipURL(platform))
            for type in DistributionType.allCases {
                try? fileManager.removeItem(at: layout.artifactURL(platform, type))
            }
        }
    }

    func run() async throws {
        let targets = try Self.parsePlatforms(platforms)
        // Resolve ONCE so every platform archives under the SAME build number — that shared build is what
        // makes this one coordinated release (one tag, one GitHub Release) instead of three separate ones.
        let version = ReleaseVersion.resolve(micro: micro, buildOverride: build)

        ArmadorLog.output
            .info("▶︎ release-all \(version.marketing) (\(version.build)) → \(targets.map(\.rawValue).joined(separator: ", "))")

        // Clean slate: `retain` bundles EVERY app-store artifact + dSYM zip it finds in build/, so a
        // leftover artifact from an earlier single-platform run would silently ride along into this
        // release. Clear them first so the coordinated release contains exactly what THIS invocation
        // builds — deterministic, and safe (build/ is gitignored, everything here is regenerated below).
        try Self.clearStagedArtifacts(ReleaseLayout.fromEnvironment())

        // app-store only: this is the TestFlight/store path. Ad-hoc/development are single-platform,
        // opt-in exports, not a coordinated "release".
        let type = DistributionType.appStore
        for platform in targets {
            ArmadorLog.output.info("\n── \(platform.rawValue) ──")
            let archiveArguments = [
                platform.rawValue,
                "--build", version.build,
                "--micro", String(micro),
                "--xcodebuild=\(route.rawValue)"
            ]
            try await ArchiveCommand.parse(archiveArguments).run()
            try await ExportCommand.parse([platform.rawValue, type.rawValue]).run()
            try await ValidateCommand.parse([platform.rawValue]).run()
        }

        // Local retention only (tag + manifest + git-tracked record + per-platform dSYMs). Attaching the
        // GitHub Release needs the tag on the remote, and pushing it is a manual gate (ADR-0020) — so it
        // is deliberately NOT part of this command; `--skip-git-hub` keeps this a clean, local, exit-0
        // staging step. `retain` scans build/ and bundles every platform present into the one tag.
        ArmadorLog.output.info("\n── retain ──")
        try await RetainCommand.parse(["--skip-git-hub"]).run()

        ArmadorLog.output.info("""

        ✓ release-all staged \(version.tag) — retained locally, NOT uploaded.
          Next:
            git push origin \(version.tag)   # push the build-pinned tag (manual gate)
            mise run upload-all               # phase 3: upload every platform to App Store Connect
            mise run publish-release          # attach + publish the GitHub Release to the pushed tag
        """)
    }
}
