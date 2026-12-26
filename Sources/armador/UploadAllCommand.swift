//
//  UploadAllCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The upload half of a release, run by `release-all` or by itself to retry: nothing here builds or
//  re-signs, it sends the already built artifacts, so a failed upload is a plain retry. It runs
//  `UploadCommand` per platform, so there is one upload implementation.
//

import ArgumentParser
import Logging
import ReleaseCore

struct UploadAllCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "upload-all",
        abstract: "Upload every requested platform's app-store artifact to App Store Connect (the upload half of a release)."
    )

    @Option(name: .long, help: "Comma-separated platforms (default: the default scheme's).")
    var platforms: String?

    @Flag(name: .long, help: UploadCheck.skipHelp)
    var skipUploadCheck = false

    func run() async throws {
        let targets = try ReleaseAllCommand.parsePlatforms(platforms)
        let layout = ReleaseLayout.fromEnvironment()
        try await requireRelease(targets, layout: layout)
        try await UploadCheck.run(skip: skipUploadCheck, platforms: targets)
        for platform in targets {
            ArmadorLog.output.info("\n── upload \(platform.rawValue) ──")
            try await UploadCommand.parse([platform.rawValue]).upload()
        }
        ArmadorLog.output.info("\n✓ upload-all complete for \(targets.map(\.rawValue).joined(separator: ", ")).")
    }

    /// Refuses staged artifacts that are not one release's (`StagedRelease`), as a `ValidationError`.
    private func requireRelease(_ targets: [Platform], layout: ReleaseLayout) async throws {
        let artifacts = targets.map {
            StagedRelease.Artifact(platform: $0, build: StagedArtifact.build($0, .appStore, layout: layout))
        }
        let record = VersionState.read(layout).map {
            StagedRelease.Record(version: $0, commit: VersionState.readCommit(layout))
        }
        let tags = try await ReleaseGit.releaseTags(ofBuilds: Set(artifacts.compactMap(\.build)))
        do {
            try StagedRelease.check(artifacts, tags: tags, record: record)
        } catch {
            throw ValidationError(error.description)
        }
    }
}
