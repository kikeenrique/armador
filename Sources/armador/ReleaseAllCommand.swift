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
///
/// `--trial` runs the same per-platform steps on `HEAD`, with one version of its own and in a folder of
/// its own, and tags, publishes and uploads nothing. `ReleasePlan` decides the steps of both.
struct ReleaseAllCommand: AsyncParsableCommand {
    /// What one run builds, and where it stages it.
    private struct Run {
        let targets: [Platform]
        let version: ReleaseVersion
        let origin: ReleaseVersionOrigin
        let layout: ReleaseLayout

        var platformList: String {
            targets.map(\.rawValue).joined(separator: ",")
        }
    }

    static let configuration = CommandConfiguration(
        commandName: "release-all",
        abstract: "Release the pushed tag: archive + export + validate per platform, GitHub Release, upload."
    )

    @Argument(help: "Release tag (default: the one that points at HEAD, else the recorded version's).")
    var tagOverride: String?

    @OptionGroup var options: ReleaseOptions

    @Flag(name: .long, help: """
    Try the release on HEAD, with no tag: archive, export and validate every platform under one version, \
    then stop. Tags, publishes and uploads nothing.
    """)
    var trial = false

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

    func validate() throws {
        if trial, let refusal = ReleaseTrial.refusal(tag: tagOverride,
                                                     noUpload: options.noUpload,
                                                     skipUploadCheck: options.skipUploadCheck) {
            throw ValidationError(refusal)
        }
    }

    func run() async throws {
        let targets = try await checkRequirements()
        if trial {
            try await runTrial(targets)
        } else {
            try await runRelease(targets)
        }
    }

    /// Checks what needs neither the tag nor GitHub, and returns the platforms to build. `release` calls
    /// it before it tags and pushes.
    func checkRequirements() async throws -> [Platform] {
        let targets = try Self.parsePlatforms(options.platforms)
        // Each archive and export checks the pinned Xcode too; checked here first so a mismatch stops
        // the release before the gate asks GitHub anything.
        try await XcodePinGate.require()
        // Each archive and export checks the team too; checked here as well so a missing one stops the
        // release before the gate asks GitHub anything and before staged artifacts are cleared.
        _ = try ReleaseConfig.teamID()
        return targets
    }

    /// Releases the pushed tag on `targets`, which ``checkRequirements()`` returned.
    func runRelease(_ targets: [Platform]) async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let release = try await releaseTag(layout)
        let tag = release.name
        let version = release.version
        if let note = release.note {
            ArmadorLog.output.info("\(note)")
        }
        let run = Run(targets: targets, version: version, origin: .tag(tag), layout: layout)
        ArmadorLog.output.info("▶︎ release-all \(version.marketing) (\(version.build)) → \(run.platformList)")
        try await perform(run)

        if options.noUpload {
            ArmadorLog.output.info("""

            ✓ release-all \(tag): built and on GitHub, NOT uploaded.
              Next: mise run upload-all --platforms \(run.platformList)
            """)
            return
        }
        ArmadorLog.output.info("""

        ✓ release-all \(tag): built, on GitHub and uploaded.
          Check processing: mise run status <platform>
        """)
    }

    /// The tag to release (`ReleaseTag`), its refusal as a `ValidationError`.
    private func releaseTag(_ layout: ReleaseLayout) async throws -> ReleaseTag {
        let atHead = try await ReleaseGit.releaseTagsAtHead()
        do {
            return try ReleaseTag.resolve(typed: tagOverride, atHead: atHead, recorded: VersionState.read(layout))
        } catch {
            throw ValidationError(error.description)
        }
    }

    private func runTrial(_ targets: [Platform]) async throws {
        let version = ReleaseVersion.resolve()
        let subject = try await ReleaseTrial(version: version,
                                             commit: ReleaseGit.head(),
                                             hasUncommittedChanges: !ReleaseGit.uncommitted().isEmpty)
        let layout = ReleaseLayout.fromEnvironment().trial
        let run = Run(targets: targets, version: version, origin: .trial, layout: layout)
        ArmadorLog.output.info("▶︎ release-all --trial \(version.marketing) (\(version.build)) → \(run.platformList)")
        ArmadorLog.output.info("\(subject.openingLine)")
        try await perform(run)
        ArmadorLog.output.info("\n\(subject.summary(platforms: targets, skipValidate: options.skipValidate))")
    }

    /// Runs the plan's steps in order, through the same code for a real release and a trial.
    private func perform(_ run: Run) async throws {
        let steps = ReleasePlan.steps(trial: trial,
                                      platforms: run.targets,
                                      skipValidate: options.skipValidate,
                                      noUpload: options.noUpload)
        for step in steps {
            try await perform(step, of: run)
        }
    }

    private func perform(_ step: ReleasePlan.Step, of run: Run) async throws {
        switch step {
        case .requirePushedTag:
            try await ReleaseGit.requireReleasable(tag: run.version.tag)
        case .clearStagedArtifacts:
            // Another platform's artifact from this same build survives (per-platform runs); anything
            // staged under another build is cleared so retain and upload-all cannot pick it up.
            for (platform, type) in StagedArtifact.toClear(for: run.targets, build: run.version.build, layout: run.layout) {
                StagedArtifact.remove(platform, type, layout: run.layout)
            }
        case .clearTrial:
            if FileManager.default.fileExists(atPath: run.layout.buildDir.path) {
                try FileManager.default.removeItem(at: run.layout.buildDir)
            }
        case let .archive(platform):
            ArmadorLog.output.info("\n── \(platform.rawValue) ──")
            let archiveArguments = [
                platform.rawValue,
                "--build", run.version.build,
                "--marketing", run.version.marketing,
                "--xcodebuild=\(options.route.rawValue)"
            ]
            try await ArchiveCommand.parse(archiveArguments).archive(stamping: run.origin, layout: run.layout)
        case let .auditArchive(platform):
            try await auditArchive(of: platform, in: run)
        case let .exportAppStore(platform):
            // App Store only: ad-hoc and development are single-platform exports, not a release.
            try await ExportCommand.parse([platform.rawValue, DistributionType.appStore.rawValue]).export(layout: run.layout)
        case let .validate(platform):
            let artifact = run.layout.artifactURL(platform, .appStore).path
            try await ValidateCommand.parse([platform.rawValue, "--artifact", artifact]).run()
        case .gitHubRelease:
            ArmadorLog.output.info("\n── GitHub Release ──")
            try await RetainCommand.parse([run.version.tag]).run()
        case .upload:
            ArmadorLog.output.info("\n── upload ──")
            let uploadArguments = ["--platforms", run.platformList] + (options.skipUploadCheck ? ["--skip-upload-check"] : [])
            try await UploadAllCommand.parse(uploadArguments).run()
        }
    }

    /// Runs the app's archive audit on the archive just written, or says that the app defines none.
    private func auditArchive(of platform: Platform, in run: Run) async throws {
        let task = ReleaseHook.archiveAuditTask
        guard let audit = try ReleaseHook(task: task, tasks: FactsAccess.require().tasks) else {
            ArmadorLog.output.info("\(ReleaseHook.outcomeLine(task: task, outcome: .undefined, platform: platform))")
            return
        }
        let environment = ReleaseHookEnvironment.archiveAudit(archive: run.layout.archiveURL(platform, version: run.version),
                                                              platform: platform,
                                                              scheme: ReleaseConfig.scheme,
                                                              version: run.version)
        try await Shell.run("mise", audit.miseArguments(appending: [platform.rawValue]), environment: environment)
        ArmadorLog.output.info("\(ReleaseHook.outcomeLine(task: task, outcome: .passed, platform: platform))")
    }
}
