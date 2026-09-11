//
//  CodeMeasures.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One dated measurement of the codebase — the row model behind `armador measures`. It joins the two
//  sources the command reads: sitrep's type counts (optional to a field, because sitrep is an external
//  tool that may be absent or may rename a key) and the native production/tests/tooling line split,
//  which is computed from `git ls-files` and is therefore never optional.
//
//  Rendering mirrors ``MachineShape``: `humanReadable` for a terminal (aligned `key: value` lines, an
//  absent sitrep number rendering `?`) and `jsonReport()` for anything that wants the stable shape.
//  The per-category FILE counts and the branch are JSON-only — the markdown table
//  (``CodeMeasuresTable``) is already sixteen columns wide without them.
//

import Foundation

/// The measurements recorded for one commit.
public struct CodeMeasures: Codable, Equatable, Sendable {
    /// UTC calendar date, `YYYY-MM-DD`.
    public let date: String
    /// Short (8) commit hash the measurement describes.
    public let commit: String
    /// Branch name, when git could name one — `HEAD` on a detached CI checkout, `nil` if unavailable.
    public let branch: String?

    /// Files sitrep walked. Untracked files included, so this need not equal the split's file sum.
    public let scannedFiles: Int?
    /// Every line sitrep saw, comments and blanks included.
    public let totalLines: Int?
    /// Lines with comments and blanks stripped.
    public let sourceLines: Int?
    public let structs: Int?
    public let classes: Int?
    public let enums: Int?
    public let protocols: Int?
    public let extensions: Int?
    /// Types conforming to `SwiftUI.View`.
    public let swiftUIViews: Int?
    public let longestFileName: String?
    public let longestFileLines: Int?
    public let longestTypeName: String?
    public let longestTypeLines: Int?

    /// `Projects/<Module>/Sources/**`.
    public let production: CodeSplit
    /// Every test directory, plus the Example and accessibility host apps.
    public let tests: CodeSplit
    /// Manifests, scripts, and `Projects/tools/**`.
    public let tooling: CodeSplit

    /// Whether sitrep contributed anything at all. `armador measures --record` refuses to write a row
    /// when this is `false`: a `?`-filled row is not a measurement.
    public var hasTypeCounts: Bool {
        scannedFiles != nil || structs != nil || totalLines != nil
    }

    /// A `name (lines)` rendering for the longest file, `?` when sitrep gave us neither.
    public var longestFile: String {
        superlative(name: longestFileName, value: longestFileLines)
    }

    /// A `name (lines)` rendering for the longest type, `?` when sitrep gave us neither.
    public var longestType: String {
        superlative(name: longestTypeName, value: longestTypeLines)
    }

    /// The human report: one aligned `key: value` line per fact, newline-separated, no trailing
    /// newline. A sitrep number we do not have renders `?` — the same convention the table uses.
    public var humanReadable: String {
        let rows: [(String, String)] = [
            ("date", date),
            ("commit", commit),
            ("branch", branch ?? "?"),
            ("files (sitrep)", cell(scannedFiles)),
            ("lines", cell(totalLines)),
            ("source lines", cell(sourceLines)),
            ("production", bucket(production)),
            ("tests", bucket(tests)),
            ("tooling", bucket(tooling)),
            ("structs", cell(structs)),
            ("classes", cell(classes)),
            ("enums", cell(enums)),
            ("protocols", cell(protocols)),
            ("extensions", cell(extensions)),
            ("SwiftUI views", cell(swiftUIViews)),
            ("longest file", longestFile),
            ("longest type", longestType)
        ]
        let width = rows.map(\.0.count).max() ?? 0
        return rows
            .map { "\(($0.0 + ":").padding(toLength: width + 2, withPad: " ", startingAt: 0))\($0.1)" }
            .joined(separator: "\n")
    }

    public init(date: String,
                commit: String,
                branch: String?,
                scannedFiles: Int?,
                totalLines: Int?,
                sourceLines: Int?,
                structs: Int?,
                classes: Int?,
                enums: Int?,
                protocols: Int?,
                extensions: Int?,
                swiftUIViews: Int?,
                longestFileName: String?,
                longestFileLines: Int?,
                longestTypeName: String?,
                longestTypeLines: Int?,
                production: CodeSplit,
                tests: CodeSplit,
                tooling: CodeSplit) {
        self.date = date
        self.commit = commit
        self.branch = branch
        self.scannedFiles = scannedFiles
        self.totalLines = totalLines
        self.sourceLines = sourceLines
        self.structs = structs
        self.classes = classes
        self.enums = enums
        self.protocols = protocols
        self.extensions = extensions
        self.swiftUIViews = swiftUIViews
        self.longestFileName = longestFileName
        self.longestFileLines = longestFileLines
        self.longestTypeName = longestTypeName
        self.longestTypeLines = longestTypeLines
        self.production = production
        self.tests = tests
        self.tooling = tooling
    }

    /// Build a row from a decoded sitrep document (`nil` when sitrep was unavailable) and the
    /// aggregated split, so the command stays a thin assembly of the two sources.
    public init(date: String,
                commit: String,
                branch: String?,
                sitrep: SitrepReport?,
                splits: [SwiftFileCategory: CodeSplit]) {
        self.init(date: date,
                  commit: commit,
                  branch: branch,
                  scannedFiles: sitrep?.scanStats?.scannedFiles,
                  totalLines: sitrep?.scanStats?.totalLinesOfCode,
                  sourceLines: sitrep?.scanStats?.totalStrippedLinesOfCode,
                  structs: sitrep?.objects?.structs,
                  classes: sitrep?.objects?.classes,
                  enums: sitrep?.objects?.enums,
                  protocols: sitrep?.objects?.protocols,
                  extensions: sitrep?.objects?.extensions,
                  swiftUIViews: sitrep?.swiftUIViews,
                  longestFileName: sitrep?.scanStats?.longestFile?.name,
                  longestFileLines: sitrep?.scanStats?.longestFile?.value,
                  longestTypeName: sitrep?.scanStats?.longestType?.name,
                  longestTypeLines: sitrep?.scanStats?.longestType?.value,
                  production: splits[.production] ?? .empty,
                  tests: splits[.tests] ?? .empty,
                  tooling: splits[.tooling] ?? .empty)
    }

    /// The JSON report: the stable `Codable` shape, sorted keys. No trailing newline.
    public func jsonReport() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        // JSONEncoder emits UTF-8 by construction, so the decode cannot fail; `{}` is an unreachable
        // fallback kept only so the report has no optional to unwrap at the call site.
        return String(bytes: data, encoding: .utf8) ?? "{}"
    }

    private func cell(_ value: Int?) -> String {
        value.map(String.init) ?? "?"
    }

    private func bucket(_ split: CodeSplit) -> String {
        "\(split.lines) lines in \(split.files) files"
    }

    private func superlative(name: String?, value: Int?) -> String {
        guard let name else {
            return "?"
        }
        guard let value else {
            return name
        }
        return "\(name) (\(value))"
    }
}
