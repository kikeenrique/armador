//
//  RetainCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

/// Retains the exact bytes of a build, keyed to its tag, before upload — TestFlight expires builds, so
/// App Store Connect is not an archive.
///
/// Collects every artifact staged under the recorded build and each platform's dSYMs, writes a
/// checksummed manifest and its git-tracked record under `documentation/releases/`, and creates a
/// published GitHub Release attached to the pushed tag (`armador tag` made it; when it is missing
/// locally it is still created at the build commit).
struct RetainCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "retain",
        abstract: "Retain artifacts + dSYMs + manifest to a per-tag GitHub Release (published), before upload."
    )

    @Argument(help: "Release tag, the recorded version's (default: derived from it, e.g. v2026.07.100_2607181747).")
    var tagOverride: String?

    /// Published unless asked otherwise: drafts pile up unpublished.
    @Flag(name: .long, inversion: .prefixedNo, help: "Create the GitHub Release as a draft (default: no, published).")
    var draft = false

    /// Named explicitly because the property's derived spelling splits the brand, `--skip-git-hub`; that
    /// spelling stays accepted so an existing caller does not break.
    @Flag(name: [.customLong("skip-github"), .customLong("skip-git-hub")],
          help: "Build the manifest + record but skip the `gh release` call (dry run).")
    var skipGitHub = false

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let fileManager = FileManager.default

        let version = try resolveVersion(layout)
        let tag = try releaseTag(for: version)
        let commit = try await buildCommit(for: tag, layout: layout)

        // 1. Collect every type-tagged artifact staged under this build.
        var artifacts: [ReleaseManifest.Artifact] = []
        var assetPaths: [String] = []
        var platforms: [Platform] = []
        for platform in Platform.releasable {
            for type in DistributionType.allCases where type.supports(platform) {
                let url = layout.artifactURL(platform, type)
                guard fileManager.fileExists(atPath: url.path) else {
                    continue
                }
                // A per-platform run can leave another build's artifact staged; never file it here.
                guard StagedArtifact.build(platform, type, layout: layout) == version.build else {
                    ArmadorLog.output.info("↷ skipping \(url.lastPathComponent): not from build \(version.build)")
                    continue
                }
                let sha = try Checksum.sha256(ofFileAt: url)
                let bytes = try (fileManager.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
                artifacts.append(ReleaseManifest.Artifact(
                    platform: platform,
                    distributionType: type,
                    fileName: url.lastPathComponent,
                    sha256: sha,
                    byteCount: bytes
                ))
                assetPaths.append(url.path)
                if !platforms.contains(platform) {
                    platforms.append(platform)
                }
            }
        }

        guard !artifacts.isEmpty else {
            throw ValidationError(
                "No artifacts from build \(version.build) in \(layout.buildDir.path). "
                    + "Run `mise run export <platform> app-store` first."
            )
        }

        // 2. Zip the dSYMs of each platform filed above (type-agnostic — one zip per platform).
        for platform in platforms {
            if let zip = try await zipDSYMs(platform: platform, version: version, layout: layout, fileManager: fileManager) {
                assetPaths.append(zip.path)
            }
        }

        // 3. Manifest — the checksummed "what shipped" record.
        let recordURL = layout.releaseRecordsDir.appendingPathComponent("\(tag).json")
        let manifest = ReleaseManifest(
            tag: tag,
            version: version,
            commit: commit,
            createdAtUTC: ReleaseManifest.createdAtUTC(existingRecord: try? Data(contentsOf: recordURL),
                                                       build: version.build,
                                                       now: Date()),
            artifacts: artifacts
        )
        let manifestURL = layout.buildDir.appendingPathComponent("release-manifest.json")
        try manifest.jsonData().write(to: manifestURL)
        assetPaths.append(manifestURL.path)

        // 4. Git-tracked release record (survives even if the binary store is pruned).
        try fileManager.createDirectory(at: layout.releaseRecordsDir, withIntermediateDirectories: true)
        try manifest.jsonData().write(to: recordURL)

        ArmadorLog.output.info("Retaining \(artifacts.count) artifact(s) for \(tag) — \(version.marketing) (\(version.build)):")
        for artifact in artifacts {
            ArmadorLog.output.info("  •\(artifact.fileName)  \(artifact.sha256.prefix(12))…")
        }

        // 5. Git creates the tag, so it never depends on the Release being published.
        try await ensureLocalTag(tag, at: commit, version: version)

        // 6. GitHub Release with everything attached.
        if skipGitHub {
            ArmadorLog.output.info("↷ --skip-github: local tag + manifest + record written; `gh release` not called.")
            return
        }

        // The Release attaches to the tag and never creates it, so the tag must already be on GitHub;
        // pushing it is the owner's step. Asked through `gh`, not git over SSH (`ReleaseGit`).
        guard let remoteTag = try await ReleaseGit.remoteTagObject(tag) else {
            throw ValidationError("Tag \(tag) isn't on GitHub yet — push it, then re-run:\n  git push origin \(tag)")
        }
        guard await remoteTag == ReleaseGit.tagObject(tag) else {
            throw ValidationError("Tag \(tag) on GitHub isn't the local tag: one of them was moved.")
        }

        var ghArgs = [
            "release",
            "create",
            tag,
            "--verify-tag",
            "--title",
            tag,
            "--notes",
            "Release \(version.marketing) (\(version.build)) — \(commit.prefix(12))"
        ]
        if draft {
            ghArgs.append("--draft")
        }
        ghArgs.append(contentsOf: assetPaths)
        try await Shell.run("gh", ghArgs)

        ArmadorLog.output.info("✓ retained \(tag) to a \(draft ? "draft " : "")GitHub Release (attached to the existing tag).")
    }

    /// Creates the annotated tag at the build commit unless it already points there; one pointing
    /// elsewhere is an error. Local only — pushing it is the caller's manual gate.
    private func ensureLocalTag(_ tag: String, at commit: String, version: ReleaseVersion) async throws {
        let existing = await (try? Shell.run("git", ["rev-list", "-n", "1", tag], echo: false, stream: false))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing, !existing.isEmpty {
            guard existing == commit else {
                throw ValidationError(
                    "Tag \(tag) already exists but points at \(existing.prefix(12)), not the build "
                        + "commit \(commit.prefix(12)). Delete or move it, then re-run."
                )
            }
            return
        }
        try await Shell.run("git", [
            "tag", "-a", tag, commit,
            "-m", "Release \(version.marketing) (\(version.build))"
        ])
        ArmadorLog.output.info("✓ created local annotated tag \(tag) → \(commit.prefix(12)). Push it:  git push origin \(tag)")
    }

    /// The commit the build was archived from, not wherever `HEAD` is: `retain` is re-run once the tag
    /// is pushed, by which time `HEAD` may have moved on. Resolution order:
    ///   1. the commit recorded at `archive` time (`VersionState`) — truthful across a moved `HEAD`;
    ///   2. else the existing tag's target, if a prior `retain` already created it;
    ///   3. else `HEAD` — the genuine first-retain case with nothing recorded yet.
    private func buildCommit(for tag: String, layout: ReleaseLayout) async throws -> String {
        let tagged = try? await Shell.run("git", ["rev-list", "-n", "1", tag], echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let head = try await Shell.run("git", ["rev-parse", "HEAD"], echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return VersionState.resolveBuildCommit(recorded: VersionState.readCommit(layout), taggedTarget: tagged, head: head)
    }

    /// The tag to file the recorded build under (`ReleaseTag.toPublish`), its refusal as a `ValidationError`.
    private func releaseTag(for version: ReleaseVersion) throws -> String {
        do {
            return try ReleaseTag.toPublish(typed: tagOverride, recorded: version)
        } catch {
            throw ValidationError(error.description)
        }
    }

    private func resolveVersion(_ layout: ReleaseLayout) throws -> ReleaseVersion {
        if let recorded = VersionState.read(layout) {
            return recorded
        }
        throw ValidationError(
            "No build/release-version.json — run `mise run release-tag` (or `mise run archive <platform>`) first, "
                + "so the version is recorded."
        )
    }

    /// Zip the platform's Organizer `.xcarchive/dSYMs` → `build/dSYMs-<platform>.zip`; nil if no archive.
    private func zipDSYMs(platform: Platform,
                          version: ReleaseVersion,
                          layout: ReleaseLayout,
                          fileManager: FileManager) async throws -> URL? {
        let dSYMsDir = layout.archiveURL(platform, version: version).appendingPathComponent("dSYMs")
        guard fileManager.fileExists(atPath: dSYMsDir.path) else {
            return nil
        }
        let zipURL = layout.dSYMsZipURL(platform)
        try? fileManager.removeItem(at: zipURL)
        // `ditto -c -k` produces a standard zip; run from the dSYMs dir so paths aren't absolute.
        try await Shell.run("ditto", ["-c", "-k", "--keepParent", dSYMsDir.path, zipURL.path], echo: false)
        return zipURL
    }
}
