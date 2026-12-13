//
//  ResultsArchivePlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Where a finished `armador test` run copies its result bundle, raw log and run summary on the
/// runner's own disk, so a green run's bundle survives failure-only artifact uploads.
///
/// Pure: every decision is computed from injected inputs; the best-effort filesystem work is
/// `ResultsArchive`'s in the armador target. It lives in the CLI rather than workflow YAML because
/// `armador test` owns the result naming (ADR-0003). `specs/build-and-commands.md` § Runner-local
/// results archive.
public struct ResultsArchivePlan: Sendable {
    /// One entry of the archive root's listing, as the command layer read it.
    public struct DirectoryEntry: Sendable, Equatable {
        public let url: URL
        public let isDirectory: Bool
        public let isSymbolicLink: Bool
        public let modificationDate: Date

        public init(url: URL, isDirectory: Bool, isSymbolicLink: Bool, modificationDate: Date) {
            self.url = url
            self.isDirectory = isDirectory
            self.isSymbolicLink = isSymbolicLink
            self.modificationDate = modificationDate
        }
    }

    /// The one archive root, relative to the user's home directory: `ci-results/<app name, lowercased>`.
    /// Not a knob of its own: it is stated in `--archive-results`' help text, so the invocation plus
    /// `--help` tells the whole story.
    public static let relativeRoot = "ci-results/" + AppIdentity.name.lowercased()

    /// Run directories older than this are pruned. A week keeps "what did last night's lane do?"
    /// answerable while bounding a persistent runner's disk.
    public static let retention: TimeInterval = 7 * 24 * 60 * 60

    /// The archive root — every path this plan produces is under it, and prune never leaves it.
    public let root: URL

    /// One directory per CI run: `<GITHUB_RUN_NUMBER>-<GITHUB_RUN_ATTEMPT>`, else a UTC timestamp.
    /// Labels are unique across a run, so every invocation of the run shares it with no per-job
    /// subdirectory.
    public let runDirectory: URL

    /// This run's result bundle, raw xcodebuild log and Markdown run summary.
    public let sources: [URL]

    private let now: Date

    public var destinations: [URL] {
        sources.map(destination(for:))
    }

    /// `nil` — archiving off — unless the invocation passed `--archive-results`. Only the flag
    /// activates it, so who archives is readable off the command line; `environment` only names the
    /// run directory.
    public init?(requested: Bool,
                 environment: [String: String],
                 label: String,
                 buildDir: URL,
                 homeDirectory: URL,
                 now: Date) {
        guard requested else {
            return nil
        }
        root = homeDirectory.appendingPathComponent(Self.relativeRoot)
        runDirectory = root.appendingPathComponent(
            Self.runDirectoryName(environment: environment, now: now)
        )
        sources = [
            TestInvocation.resultBundleURL(label: label, buildDir: buildDir),
            TestInvocation.rawLogURL(label: label, buildDir: buildDir),
            TestInvocation.summaryURL(label: label, buildDir: buildDir)
        ]
        self.now = now
    }

    /// `<run number>-<attempt>` on GitHub (attempt defaults to 1 if the runner ever omits it), else a
    /// sortable UTC timestamp so a local/opt-in run still gets one directory per invocation batch.
    static func runDirectoryName(environment: [String: String], now: Date) -> String {
        if let number = environment["GITHUB_RUN_NUMBER"], !number.isEmpty {
            let attempt = environment["GITHUB_RUN_ATTEMPT"].flatMap { $0.isEmpty ? nil : $0 } ?? "1"
            return "\(number)-\(attempt)"
        }
        var formatter = Date.ISO8601FormatStyle(timeZone: TimeZone(identifier: "UTC") ?? .gmt)
        formatter = formatter.year()
            .month()
            .day()
            .dateSeparator(.omitted)
            .time(includingFractionalSeconds: false)
            .timeSeparator(.omitted)
            .dateTimeSeparator(.standard)
        return now.formatted(formatter).replacingOccurrences(of: "T", with: "-")
    }

    /// Destination for one source, keeping its file name — a re-run of the same attempt REPLACES the
    /// bundle of the same name rather than accumulating duplicates.
    public func destination(for source: URL) -> URL {
        runDirectory.appendingPathComponent(source.lastPathComponent)
    }

    /// Which entries of the archive root's listing to delete: run directories whose mtime is strictly
    /// older than the retention window — never a symbolic link (it could lead out of the root), a
    /// dot-entry, this run's own directory, or anything whose parent is not the root.
    public func pruneCandidates(entries: [DirectoryEntry]) -> [URL] {
        let cutoff = now.addingTimeInterval(-Self.retention)
        return entries.filter { entry in
            guard entry.isDirectory, !entry.isSymbolicLink else {
                return false
            }
            let name = entry.url.lastPathComponent
            guard !name.hasPrefix("."), !name.isEmpty else {
                return false
            }
            // Compare paths, not URLs: `deletingLastPathComponent()` yields a trailing slash the root
            // URL doesn't carry, so URL equality would reject every legitimate candidate.
            let parent = entry.url.deletingLastPathComponent().standardizedFileURL.path
            guard parent == root.standardizedFileURL.path else {
                return false
            }
            guard entry.url.standardizedFileURL.path != runDirectory.standardizedFileURL.path else {
                return false
            }
            return entry.modificationDate < cutoff
        }
        .map(\.url)
    }
}
