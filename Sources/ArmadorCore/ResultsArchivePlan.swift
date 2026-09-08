//
//  ResultsArchivePlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Where a finished `armador test` run parks its own result bundle, raw log and — when the inactivity
//  watchdog killed it — its `build/host-diagnostics-<label>/` bundle, on the RUNNER'S OWN DISK
//  (TC-50). GitHub bills artifact storage as GB-hours and the account's quota was burned, so the
//  workflow uploads are failure()-only — a green run's `.xcresult` would otherwise evaporate with the
//  job. This archive keeps it, browsable in Finder/Xcode on the self-hosted runner.
//
//  It lives HERE, in the CLI, and not in workflow YAML (ADR-0022): `armador test` is the single
//  `xcodebuild test` chokepoint and already OWNS the result naming (``TestInvocation/resultBundleURL``
//  / ``TestInvocation/rawLogURL``), so every suite on every platform — including the three-pass task's
//  separate invocations — gets archiving for free and no per-job file list exists outside this type.
//  Activation is the explicit `--archive-results` flag (mise shims forward it; the CI workflows pass
//  it), so an invocation is self-describing about whether it archives.
//
//  Pure and unit-testable: activation, destination, run-directory naming and prune selection are all
//  computed from injected inputs (env dict, label, dates, a directory listing). The filesystem work is
//  the command layer's, and it is best-effort — see `ResultsArchive` in the armador target.
//

import Foundation

public struct ResultsArchivePlan: Sendable {
    /// One entry of the archive root's listing, as the command layer read it. Injected so prune
    /// selection is decided by pure logic instead of by a live `FileManager` walk.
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

    /// The one archive root, relative to the user's home directory — a constant, not a knob: it is
    /// stated in `--archive-results`' help text, so the invocation plus `--help` tells the whole story.
    public static let relativeRoot = "ci-results/exampleapp"

    /// Run directories older than this are pruned. A week keeps "what did last night's lane do?"
    /// answerable while bounding a persistent runner's disk.
    public static let retention: TimeInterval = 7 * 24 * 60 * 60

    /// The archive root — every path this plan produces is under it, and prune never leaves it.
    public let root: URL

    /// One directory per CI run: `<GITHUB_RUN_NUMBER>-<GITHUB_RUN_ATTEMPT>`, else a UTC timestamp.
    /// Labels are unique across a whole run (Unit, Unit-macOS, Snapshot, UITests-3D-orbit…),
    /// so the flat per-run directory needs no per-job subdirectory and the three-pass task's several
    /// invocations coexist in it.
    public let runDirectory: URL

    /// What this run contributes: its own result bundle, its own raw xcodebuild log, and — ONLY when
    /// the run actually produced one — its `build/host-diagnostics-<label>/` directory.
    ///
    /// The third entry is optional because the watchdog writes that directory only when it kills a
    /// silent xcodebuild (TC-71): a healthy run has nothing to add, and a plan that always listed it
    /// would print a `⚠︎` line on every green lane. Existence is decided by the command layer and
    /// injected (`hostDiagnosticsExists`) — this type never touches the filesystem.
    public let sources: [URL]

    /// This run's diagnostics directory when it exists, else `nil`. Also the last element of
    /// ``sources`` — exposed separately so a caller can say *whether* a run left evidence without
    /// re-deriving the name.
    public let hostDiagnostics: URL?

    private let now: Date

    public var destinations: [URL] {
        sources.map(destination(for:))
    }

    /// `nil` — archiving OFF — unless the invocation asked for it (`armador test … --archive-results`,
    /// forwarded by the mise suite shims; the CI workflows pass it explicitly). Activation is the
    /// FLAG, nothing else — no env sniffing, no destination knob: who archives, and where, is readable
    /// off the command line plus the flag's help text. The env dict is used only for the
    /// `GITHUB_RUN_NUMBER`/`GITHUB_RUN_ATTEMPT` run-directory naming.
    /// - Parameter hostDiagnosticsExists: whether the command layer found this label's
    ///   `build/host-diagnostics-<label>/` on disk. Owner decision, 2026-09-08: *"in case these logs
    ///   are produced, they must be archived; their size is small"* — so the watchdog's evidence
    ///   reaches the runner-local archive on the exit-4 path too, not only the CI artifact uploads.
    public init?(requested: Bool,
                 environment: [String: String],
                 label: String,
                 buildDir: URL,
                 homeDirectory: URL,
                 hostDiagnosticsExists: Bool,
                 now: Date) {
        guard requested else {
            return nil
        }
        root = homeDirectory.appendingPathComponent(Self.relativeRoot)
        runDirectory = root.appendingPathComponent(
            Self.runDirectoryName(environment: environment, now: now)
        )
        hostDiagnostics = hostDiagnosticsExists
            ? HostDiagnosticsPlan.directoryURL(label: label, buildDir: buildDir)
            : nil
        sources = [
            TestInvocation.resultBundleURL(label: label, buildDir: buildDir),
            TestInvocation.rawLogURL(label: label, buildDir: buildDir)
        ] + (hostDiagnostics.map { [$0] } ?? [])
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
    /// older than the retention window. Conservative by construction — only real directories, never
    /// symlinks (never follow one out of the root), never dot-entries, never this run's own directory,
    /// and never anything whose parent isn't the root.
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
