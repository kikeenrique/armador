//
//  ReleaseAllCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Coordinated multi-platform release, phases 0–2 (ADR-0020): archive, export and validate every
/// platform, then retain once — everything but the irreversible upload, which `upload-all` does.
///
/// The version is resolved once, so every platform shares one build number, one tag and one GitHub
/// Release. Each phase runs the existing subcommand, so there is one implementation of each.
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

    /// Parses the comma-separated `--platforms` list, its error as a `ValidationError`. Shared with
    /// `upload-all`.
    static func parsePlatforms(_ raw: String) throws -> [Platform] {
        do {
            return try Platform.parse(list: raw)
        } catch let error as PlatformListError {
            throw ValidationError(error.description)
        }
    }

    /// Removes every staged artifact and dSYM zip from `build/`, because `retain` bundles whatever it
    /// finds there and a leftover from an earlier run would ride along.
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
        // Once, so every platform archives under the same build number.
        let version = ReleaseVersion.resolve(micro: micro, buildOverride: build)

        ArmadorLog.output
            .info("▶︎ release-all \(version.marketing) (\(version.build)) → \(targets.map(\.rawValue).joined(separator: ", "))")

        try Self.clearStagedArtifacts(ReleaseLayout.fromEnvironment())

        // App Store only: ad-hoc and development are single-platform exports, not a release.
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

        // Local retention only: attaching the GitHub Release needs the tag pushed, a manual gate
        // (ADR-0020).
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
