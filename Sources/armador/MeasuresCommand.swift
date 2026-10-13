//
//  MeasuresCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador measures [--json] [--record]` — measure the codebase and, on request, append a dated row
//  to `documentation/reference/code-measures.md` (ADR-0022: the logic is in ArmadorCore, this command
//  is the I/O around it).
//
//  Two sources, because neither is sufficient alone. sitrep knows what a TYPE is (structs, classes,
//  enums, protocols, extensions, SwiftUI views) but walks a directory and counts untracked files too;
//  git knows what is TRACKED and which target a path belongs to but nothing about Swift syntax. So the
//  type counts come from `sitrep --format json` (bounded by the repo's `.sitrep.yml` exclusions) and
//  the production/tests/tooling line split is computed here from `git ls-files '*.swift'` + `wc -l`
//  semantics. The two file counts are expected to differ slightly; the doc says so.
//
//  Reporting degrades, recording does not. A missing sitrep prints a brew hint and `?` cells and still
//  exits 0 (`DepsOutdatedCommand` precedent: a report is never a gate). With `--record` the same
//  situation writes NOTHING and exits 2 — a `?`-filled row is not a measurement, and a red run is the
//  right signal that the runner lost its tooling.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct MeasuresCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "measures",
        abstract: "Measure the codebase: sitrep type counts + a production/tests/tooling line split (--record appends a row)."
    )

    @Flag(name: .long, help: "Emit the stable JSON shape instead of aligned key: value lines.")
    var json: Bool = false

    @Flag(name: .long, help: "Append today's row to the measures document (refuses, exit 2, without sitrep).")
    var record: Bool = false

    @Option(name: .long, help: "The history document, relative to the repo root.")
    var doc: String = "documentation/reference/code-measures.md"

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        var skipped: [String] = []

        let sitrep = await sitrepReport(root: root, skipped: &skipped)
        let commit = await gitValue(root: root, arguments: ["rev-parse", "--short=8", "HEAD"]) ?? "unknown"
        let branch = await gitValue(root: root, arguments: ["rev-parse", "--abbrev-ref", "HEAD"])
        let splits = await split(root: root, skipped: &skipped)
        let measures = CodeMeasures(date: today(),
                                    commit: commit,
                                    branch: branch,
                                    sitrep: sitrep,
                                    splits: splits)

        if json {
            // `--json` is for a program to read: a raw `print`, never the logger's timestamped lines.
            try print(measures.jsonReport())
        } else {
            ArmadorLog.output.info("\(measures.humanReadable)")
            for note in skipped {
                ArmadorLog.output.info("\nskipped: \(note)")
            }
        }

        guard record else {
            // A report, not a gate: never fail the task.
            return
        }
        guard sitrep != nil, measures.hasTypeCounts else {
            ArmadorLog.diagnostics.error("✗ refusing to record a row without sitrep's type counts — install it and re-run.")
            throw ExitCode(2)
        }
        try write(measures, root: root)
    }

    // MARK: The split — git ls-files + wc -l semantics

    private func split(root: URL, skipped: inout [String]) async -> [SwiftFileCategory: CodeSplit] {
        // `core.quotePath=false` so a non-ASCII path arrives verbatim rather than octal-escaped and
        // quoted, which would make it unopenable and misclassify it.
        guard let listing = try? await Shell.run("git",
                                                 ["-C", root.path, "-c", "core.quotePath=false", "ls-files", "--", "*.swift"],
                                                 echo: false,
                                                 stream: false) else {
            skipped.append("line split: `git ls-files` failed — the three buckets read zero")
            return [:]
        }
        let paths = listing.split(separator: "\n").map(String.init)
        var entries: [(path: String, lines: Int)] = []
        var missing = 0
        for path in paths {
            guard let lines = LineCounter.lines(atPath: root.appendingPathComponent(path).path) else {
                missing += 1
                entries.append((path, 0))
                continue
            }
            entries.append((path, lines))
        }
        if missing > 0 {
            skipped.append("line split: \(missing) tracked file(s) could not be read — counted as 0 lines")
        }
        return CodeSplit.aggregate(entries)
    }

    // MARK: sitrep

    private func sitrepReport(root: URL, skipped: inout [String]) async -> SitrepReport? {
        var arguments: [String] = []
        let config = root.appendingPathComponent(".sitrep.yml")
        if FileManager.default.fileExists(atPath: config.path) {
            arguments += ["--config", config.path]
        } else {
            skipped.append("sitrep: no .sitrep.yml at the repo root — counts include .build, Derived and tmp")
        }
        arguments += ["--path", root.path, "--format", "json"]

        let output: String
        do {
            output = try await Shell.run("sitrep", arguments, echo: false, stream: false)
        } catch {
            // A warning, not an error: the report still prints, with `?` for every type count.
            ArmadorLog.diagnostics.warning("✗ sitrep not found — brew install kikeenrique/tap/sitrep")
            skipped.append("sitrep: not available — every type count reads `?`")
            return nil
        }
        guard let data = output.data(using: .utf8), let report = try? SitrepReport.parse(data) else {
            skipped.append("sitrep: output was not JSON — every type count reads `?`")
            return nil
        }
        return report
    }

    // MARK: Recording the row

    private func write(_ measures: CodeMeasures, root: URL) throws {
        let url = root.appendingPathComponent(doc)
        let existing = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let updated = CodeMeasuresTable.append(row: CodeMeasuresTable.row(measures), to: existing)
        guard updated != existing else {
            ArmadorLog.output.info("\nalready recorded \(measures.commit) → \(doc)")
            return
        }
        try updated.write(to: url, atomically: true, encoding: .utf8)
        ArmadorLog.output.info("\nrecorded \(measures.commit) → \(doc)")
    }

    // MARK: Helpers

    /// A trimmed single-line `git` read, or `nil` when git could not answer (no repo, detached state
    /// with no name). Never fatal: the report is still worth printing without a branch.
    private func gitValue(root: URL, arguments: [String]) async -> String? {
        guard let output = try? await Shell.run("git", ["-C", root.path] + arguments, echo: false, stream: false) else {
            return nil
        }
        let value = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// Today's UTC calendar date. UTC, not local: rows are written by CI on one machine and read
    /// beside rows written by hand on another, and a date that shifts with the recorder's timezone
    /// would put them out of order.
    private func today() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: Date())
    }
}
