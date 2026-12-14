//
//  ResultBundleUploadPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which of a CI job's listed result bundles are small enough to upload as a GitHub artifact.
///
/// A failed run's bundle is usually tens of megabytes, but a pathological one (a UI run that captured
/// every attempt's screen recording) reaches gigabytes, and GitHub bills artifact storage as GB-hours.
/// A bundle over ``limitBytes`` is withheld: it stays in the runner's results archive that
/// `armador test --archive-results` writes. Pure: the command layer measures the bundles and reads the
/// environment (`specs/testing-strategy.md` § CI, *Result bundle uploads*).
public struct ResultBundleUploadPlan: Sendable, Equatable {
    /// One listed bundle and what the command layer measured for it.
    public struct Entry: Sendable, Equatable {
        /// The path exactly as the workflow listed it.
        public let path: String
        /// The bundle's size in bytes; `nil` when this run did not produce it.
        public let bytes: Int64?

        public init(path: String, bytes: Int64?) {
            self.path = path
            self.bytes = bytes
        }
    }

    /// The one upload limit: 200 MB (decimal). It keeps an ordinary red run's bundle on GitHub and
    /// withholds only a runaway one. A constant, not a knob: it is stated in the command's help.
    public static let limitBytes: Int64 = 200_000_000

    /// The step output the upload step reads its `path:` from.
    public static let outputName = "paths"

    /// The archive's root as a shape: the one `ResultsArchivePlan` writes under the home directory.
    public static var archiveRootShape: String {
        "~/" + ResultsArchivePlan.relativeRoot
    }

    public let entries: [Entry]
    public let limit: Int64
    /// This run's archive directory, as a shape for the log: `~/ci-results/<app name>/<run>-<attempt>/`.
    public let archiveDirectory: String

    /// The bundles that exist and are at most ``limit`` bytes — the upload step's paths.
    public var uploads: [Entry] {
        entries.filter { entry in
            entry.bytes.map { $0 <= limit } ?? false
        }
    }

    /// The bundles that exist and are over ``limit`` — kept on the runner only.
    public var withheld: [Entry] {
        entries.filter { entry in
            entry.bytes.map { $0 > limit } ?? false
        }
    }

    /// One log line per listed bundle, in the workflow's order.
    public var logLines: [String] {
        entries.map { entry in
            guard let bytes = entry.bytes else {
                return "▶ result bundle: \(entry.path) — not produced by this run"
            }
            if bytes <= limit {
                return "▶ result bundle: \(entry.path) — \(Self.megabytes(bytes)), passed to the upload "
                    + "(limit \(Self.megabytes(limit)))"
            }
            return "⚠︎ result bundle: \(entry.path) — \(Self.megabytes(bytes)), over the "
                + "\(Self.megabytes(limit)) limit, NOT uploaded; it stays in the runner's results archive "
                + "\(archiveDirectory)\(Self.fileName(entry.path))"
        }
    }

    /// The step-summary section: one table row per listed bundle.
    public var stepSummary: String {
        var lines = [
            "### Result bundles",
            "",
            "Uploaded when at most \(Self.megabytes(limit)); a larger bundle stays in the runner's results "
                + "archive, `\(archiveDirectory)`.",
            "",
            "| Bundle | Size | Uploaded |",
            "|---|---|---|"
        ]
        for entry in entries {
            let name = "`\(Self.fileName(entry.path))`"
            guard let bytes = entry.bytes else {
                lines.append("| \(name) | — | not produced by this run |")
                continue
            }
            if bytes <= limit {
                lines.append("| \(name) | \(Self.megabytes(bytes)) | yes |")
            } else {
                lines.append("| \(name) | \(Self.megabytes(bytes)) | **no**: over the limit; in the runner's "
                    + "archive, `\(archiveDirectory)\(Self.fileName(entry.path))` |")
            }
        }
        return lines.joined(separator: "\n") + "\n\n"
    }

    /// - Parameters:
    ///   - entries: the listed bundles in the workflow's order, each with its measured size.
    ///   - environment: read only for `GITHUB_RUN_NUMBER` / `GITHUB_RUN_ATTEMPT`, which name the archive's
    ///     run directory exactly as `ResultsArchivePlan` names it; off GitHub the placeholder shape stays.
    ///   - limit: ``limitBytes``; a test passes its own.
    public init(entries: [Entry], environment: [String: String], limit: Int64 = Self.limitBytes) {
        self.entries = entries
        self.limit = limit
        let onGitHub = !(environment["GITHUB_RUN_NUMBER"] ?? "").isEmpty
        let runDirectory = if onGitHub {
            ResultsArchivePlan.runDirectoryName(environment: environment, now: Date())
        } else {
            "<run number>-<attempt>"
        }
        archiveDirectory = "\(Self.archiveRootShape)/\(runDirectory)/"
    }

    /// Decimal megabytes with one decimal, computed in integers so every host renders it the same.
    static func megabytes(_ bytes: Int64) -> String {
        let tenths = (bytes + 50000) / 100_000
        return "\(tenths / 10).\(tenths % 10) MB"
    }

    /// The last path component, which is the name the archive keeps.
    static func fileName(_ path: String) -> String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    /// The `GITHUB_OUTPUT` block: `paths` as a multi-line value, one upload path per line, empty when
    /// nothing is to be uploaded so the upload step's `if:` can skip it.
    public func githubOutput(delimiter: String) -> String {
        let lines = [
            "\(Self.outputName)<<\(delimiter)"
        ] + uploads.map(\.path) + [
            delimiter
        ]
        return lines.joined(separator: "\n") + "\n"
    }
}
