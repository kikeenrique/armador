//
//  RetainCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Phase 2 (ADR-0020 facet d): retain the exact bytes permanently, keyed to the `v` tag, BEFORE upload —
//  so a failed or not-yet-run upload never loses a binary (TestFlight expires builds after ~90 days, so
//  App Store Connect is not archival). Scans `build/` for every produced type-tagged artifact, zips each
//  platform's dSYMs, writes a checksummed manifest, drops it into the git-tracked
//  `documentation/releases/` record, creates a real annotated git tag at the build commit, and — once
//  that tag is pushed — drafts a GitHub Release ATTACHED to it. The tag is a first-class git object, not
//  something the Release conjures on publish; publishing the draft is then a pure visibility flip.
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

struct RetainCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "retain",
        abstract: "Retain artifacts + dSYMs + manifest to a per-tag GitHub Release (draft), before upload."
    )

    @Argument(help: "Release tag (default: derived from the recorded version, e.g. v2026.07.100_2607181747).")
    var tagOverride: String?

    @Flag(name: .long, inversion: .prefixedNo, help: "Create the GitHub Release as a draft (default: yes).")
    var draft = true

    @Flag(name: .long, help: "Build the manifest + record but skip the `gh release` call (dry run).")
    var skipGitHub = false

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let fileManager = FileManager.default

        let version = try resolveVersion(layout)
        // Tag = marketing + build (unique per build), unless the caller overrides it.
        let tag = tagOverride ?? version.tag
        let commit = try await buildCommit(for: tag, layout: layout)

        // 1. Collect every type-tagged artifact this cycle produced.
        var artifacts: [ReleaseManifest.Artifact] = []
        var assetPaths: [String] = []
        for platform in Platform.allCases {
            for type in DistributionType.allCases where type.supports(platform) {
                let url = layout.artifactURL(platform, type)
                guard fileManager.fileExists(atPath: url.path) else {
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
            }
        }

        guard !artifacts.isEmpty else {
            throw ValidationError("No exported artifacts found in \(layout.buildDir.path). Run `release export …` first.")
        }

        // 2. Zip each archived platform's dSYMs (type-agnostic — one zip per platform).
        for platform in Platform.allCases {
            if let zip = try await zipDSYMs(platform: platform, version: version, layout: layout, fileManager: fileManager) {
                assetPaths.append(zip.path)
            }
        }

        // 3. Manifest — the checksummed "what shipped" record.
        let manifest = ReleaseManifest(
            tag: tag,
            version: version,
            commit: commit,
            createdAtUTC: ISO8601DateFormatter().string(from: Date()),
            artifacts: artifacts
        )
        let manifestURL = layout.buildDir.appendingPathComponent("release-manifest.json")
        try manifest.jsonData().write(to: manifestURL)
        assetPaths.append(manifestURL.path)

        // 4. Git-tracked release record (survives even if the binary store is pruned).
        let recordsDir = layout.root.appendingPathComponent("documentation/releases")
        try fileManager.createDirectory(at: recordsDir, withIntermediateDirectories: true)
        try manifest.jsonData().write(to: recordsDir.appendingPathComponent("\(tag).json"))

        ArmadorLog.output.info("Retaining \(artifacts.count) artifact(s) for \(tag) — \(version.marketing) (\(version.build)):")
        for artifact in artifacts {
            ArmadorLog.output.info("  •\(artifact.fileName)  \(artifact.sha256.prefix(12))…")
        }

        // 5. Ensure a real annotated git tag at the build commit. Git creates the tag (a first-class
        //    object), so its existence never depends on the GitHub Release being published — the Release
        //    only ever attaches to this tag.
        try await ensureLocalTag(tag, at: commit, version: version)

        // 6. Draft GitHub Release with everything attached.
        if skipGitHub {
            ArmadorLog.output.info("↷ --skip-github: local tag + manifest + record written; `gh release` not called.")
            return
        }

        // The Release ATTACHES to the tag — it never creates it (creating it would defer the tag to
        // publish, the coupling we're avoiding). So the annotated tag must already be on the remote;
        // pushing it is the manual gate. Fail early with a clear message otherwise.
        let remoteTag = try await Shell.run("git",
                                            ["ls-remote", "--tags", "origin", "refs/tags/\(tag)"],
                                            echo: false,
                                            stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !remoteTag.isEmpty else {
            throw ValidationError(
                "Tag \(tag) isn't on the remote yet — push it, then re-run:\n  git push origin \(tag)"
            )
        }

        var ghArgs = [
            "release",
            "create",
            tag,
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

    /// Create the annotated tag at the build commit if it doesn't exist yet (idempotent: a tag that
    /// already points at `commit` is reused; one pointing elsewhere is an error). Local only — pushing
    /// it is the caller's manual gate.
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

    /// The commit this release's tag should pin to — the commit the build was *archived* from, not
    /// wherever `HEAD` happens to be at retain time. `retain` is commonly re-run after the archive to
    /// attach the GitHub Release once the tag is pushed, and by then the after-run docs commit has moved
    /// `HEAD` on; deriving the build commit from `HEAD` would then disagree with the (correctly build-
    /// pinned) tag and abort. Resolution order:
    ///   1. the commit recorded at `archive` time (`VersionState`) — truthful across a moved `HEAD`;
    ///   2. else the existing tag's target, if a prior `retain` already created it;
    ///   3. else `HEAD` — the genuine first-retain case with nothing recorded yet.
    private func buildCommit(for tag: String, layout: ReleaseLayout) async throws -> String {
        let tagged = try? await Shell.run("git", ["rev-list", "-n", "1", tag], echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let head = try await Shell.run("git", ["rev-parse", "HEAD"], echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Pure selection lives in ReleaseCore so the priority order is unit-tested.
        return VersionState.resolveBuildCommit(recorded: VersionState.readCommit(layout), taggedTarget: tagged, head: head)
    }

    private func resolveVersion(_ layout: ReleaseLayout) throws -> ReleaseVersion {
        if let recorded = VersionState.read(layout) {
            return recorded
        }
        throw ValidationError(
            "No build/release-version.json — run `release archive …` before retaining so the shipped version is recorded."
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
