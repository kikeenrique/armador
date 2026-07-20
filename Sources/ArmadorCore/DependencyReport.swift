//
//  DependencyReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The dependency-freshness report (ADR-0022, from the deps-outdated Swift script): a REPORT, not a
//  gate. This file holds the PURE pieces — the row/section model, the fixed-width table formatter, the
//  parsers for each source (mise `[tools]` TOML, `Tuist/Package.resolved`, GitHub Actions `uses:`
//  pins, informational other-pins), and the outdated-decision helpers — all unit-testable. The
//  network/process side (git ls-remote tag lookups, `mise outdated`) lives in the `deps-outdated`
//  command, which feeds resolved data into these.
//

import Foundation

public struct DependencyRow: Equatable, Sendable {
    public let name: String
    public let current: String
    public let latest: String
    public let outdated: Bool? // nil = could not determine
    public let note: String

    public init(name: String, current: String, latest: String, outdated: Bool?, note: String = "") {
        self.name = name
        self.current = current
        self.latest = latest
        self.outdated = outdated
        self.note = note
    }
}

public enum DependencyReport {
    public struct PackagePin: Equatable, Sendable {
        public let identity: String
        public let location: String
        public let version: String?
        public let branch: String?
        public let revision: String?
    }

    public enum ResolvedError: Error, Equatable {
        case unparsable
    }

    /// A fixed-width table for one section (matching the script's layout), returned as text.
    public static func renderSection(title: String, rows: [DependencyRow]) -> String {
        var lines = ["\n\(title)"]
        guard !rows.isEmpty else {
            return (lines + ["  (none found)"]).joined(separator: "\n")
        }
        let nameWidth = max(rows.map(\.name.count).max() ?? 0, 4)
        let currentWidth = max(rows.map(\.current.count).max() ?? 0, 7)
        let latestWidth = max(rows.map(\.latest.count).max() ?? 0, 6)
        func pad(_ text: String, _ width: Int) -> String {
            text.padding(toLength: width, withPad: " ", startingAt: 0)
        }
        lines.append("  \(pad("NAME", nameWidth))  \(pad("CURRENT", currentWidth))  \(pad("LATEST", latestWidth))  STATUS")
        for row in rows {
            let status = switch row.outdated {
            case .some(true):
                "OUTDATED"
            case .some(false):
                "ok"
            case .none:
                "?"
            }
            let note = row.note.isEmpty ? "" : "  (\(row.note))"
            lines
                .append(
                    "  \(pad(row.name, nameWidth))  \(pad(row.current, currentWidth))  \(pad(row.latest, latestWidth))  \(status)\(note)"
                )
        }
        return lines.joined(separator: "\n")
    }

    /// The trailing `N outdated[, M unresolved (network)].` summary line.
    public static func summaryLine(rows: [DependencyRow]) -> String {
        let outdated = rows.filter { $0.outdated == true }.count
        let unresolved = rows.filter { $0.outdated == nil && $0.latest == "?" }.count
        return "\(outdated) outdated" + (unresolved > 0 ? ", \(unresolved) unresolved (network)" : "") + "."
    }

    // MARK: mise [tools]

    /// `(name, version)` pins from a `[tools]` section: `name = "v"` or `"github:o/r" = "v"`.
    public static func miseToolPins(fromTOML toml: String) -> [(name: String, version: String)] {
        var pins: [(String, String)] = []
        var inTools = false
        for line in toml.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("[") {
                inTools = trimmed == "[tools]"
                continue
            }
            guard inTools, !trimmed.hasPrefix("#") else {
                continue
            }
            if let match = trimmed.range(of: #"^(?:"([^"]+)"|([A-Za-z0-9_.:\-]+))\s*=\s*"([^"]+)""#,
                                         options: .regularExpression) {
                let pieces = String(trimmed[match]).components(separatedBy: "=")
                let name = pieces[0].trimmingCharacters(in: CharacterSet(charactersIn: " \""))
                let version = pieces[1].trimmingCharacters(in: CharacterSet(charactersIn: " \""))
                pins.append((name, version))
            }
        }
        return pins
    }

    // MARK: Tuist/Package.resolved

    /// Pins from `Package.resolved` JSON. Throws ``ResolvedError/unparsable`` if the file isn't the
    /// expected shape (distinct from a valid file with no pins, which is an empty array).
    public static func packagePins(fromResolved data: Data) throws -> [PackagePin] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let pins = object["pins"] as? [[String: Any]] else {
            throw ResolvedError.unparsable
        }
        return pins.compactMap { pin in
            guard let identity = pin["identity"] as? String,
                  let location = pin["location"] as? String,
                  let state = pin["state"] as? [String: Any] else {
                return nil
            }
            return PackagePin(identity: identity,
                              location: location,
                              version: state["version"] as? String,
                              branch: state["branch"] as? String,
                              revision: state["revision"] as? String)
        }
    }

    // MARK: GitHub Actions uses:

    /// The `owner/repo@ref` pins referenced by `uses:` in a workflow file.
    public static func actionUses(inWorkflow text: String) -> Set<String> {
        let pattern = #"uses:\s*([A-Za-z0-9_.\-]+/[A-Za-z0-9_.\-]+)(?:/[A-Za-z0-9_./\-]+)?@([A-Za-z0-9_.\-]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        var uses: Set<String> = []
        let range = NSRange(text.startIndex..., in: text)
        regex.enumerateMatches(in: text, range: range) { match, _, _ in
            guard let match,
                  let repoRange = Range(match.range(at: 1), in: text),
                  let refRange = Range(match.range(at: 2), in: text) else {
                return
            }
            uses.insert("\(text[repoRange])@\(text[refRange])")
        }
        return uses
    }

    /// The freshness row for one `owner/repo@ref` action pin given its latest tag (nil = lookup
    /// failed). Handles sha pins (verify manually), non-semver refs, and major-only floats (`@v7`).
    public static func actionRow(repo: String, ref: String, latest: Semver?) -> DependencyRow {
        guard let latest else {
            return DependencyRow(name: repo, current: "@\(ref)", latest: "?", outdated: nil, note: "tag lookup failed")
        }
        if ref.count == 40, ref.allSatisfy(\.isHexDigit) {
            return DependencyRow(
                name: repo,
                current: "@\(String(ref.prefix(7)))",
                latest: latest.raw,
                outdated: nil,
                note: "sha pin — verify manually"
            )
        }
        guard let current = Semver(tag: ref) else {
            return DependencyRow(name: repo, current: "@\(ref)", latest: latest.raw, outdated: nil, note: "non-semver ref")
        }
        // Major-only pins (@v7) float within the major: outdated only when a newer MAJOR exists.
        let majorOnly = current.parts.count == 1
        let outdated = majorOnly ? latest.parts[0] > current.parts[0] : current < latest
        return DependencyRow(
            name: repo,
            current: "@\(ref)",
            latest: latest.raw,
            outdated: outdated,
            note: majorOnly ? "major pin" : ""
        )
    }

    // MARK: Other pins (informational)

    /// Informational rows with no automated "latest" source: the sim runtime pin (mise.toml) and the
    /// CI Xcode pin (workflow). Callers pass file contents (nil if the file is absent).
    public static func otherPins(miseTOML: String?, projectWorkflow: String?) -> [DependencyRow] {
        var rows: [DependencyRow] = []
        if let toml = miseTOML,
           let match = toml.range(of: #"SIM_OS_VERSION.*default\(value='([^']+)'\)"#, options: .regularExpression) {
            let line = String(toml[match])
            if let value = line.range(of: #"'[\d.]+'"#, options: .regularExpression) {
                rows.append(DependencyRow(
                    name: "SIM_OS_VERSION (mise.toml)",
                    current: line[value].trimmingCharacters(in: CharacterSet(charactersIn: "'")),
                    latest: "-",
                    outdated: nil,
                    note: "sim runtime pin — check manually"
                ))
            }
        }
        if let workflow = projectWorkflow,
           let match = workflow.range(of: #"XCODE_VERSION:\s*'([\d.]+)'"#, options: .regularExpression) {
            let value = String(workflow[match]).components(separatedBy: "'")[1]
            rows.append(DependencyRow(
                name: "XCODE_VERSION (CI workflow)",
                current: value,
                latest: "-",
                outdated: nil,
                note: "runner-image pin — check runner-images readme"
            ))
        }
        return rows
    }
}
