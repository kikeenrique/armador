//
//  DepsOutdatedCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador deps-outdated` — report which project dependencies have newer versions (ADR-0022, from
//  the standalone deps-outdated Swift script). A REPORT, not a gate: always exits 0. Remote lookups
//  (git ls-remote) each have a short timeout and degrade to "?", so a flaky network never fails it.
//  The pure parsing/formatting/decision logic lives in `ArmadorCore` (DependencyReport / Semver); this
//  command holds only the network + process machinery (timeout runner, concurrent tag prefetch).
//  Sections: 1 mise tools · 2 Swift packages · 3 GitHub Actions · 4 other pins.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct DepsOutdatedCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "deps-outdated",
        abstract: "Report newer versions of mise tools, Swift packages, and GitHub Actions (never fails)."
    )

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root.path
        let remotes = RemoteTags()
        var skipped: [String] = []

        let sections: [(title: String, rows: [DependencyRow])] = [
            ("mise-managed tools (mise.toml [tools])", miseTools(root: root, skipped: &skipped)),
            ("Swift packages (Tuist/Package.resolved)", swiftPackages(root: root, remotes: remotes, skipped: &skipped)),
            ("GitHub Actions (.github/workflows)", githubActions(root: root, remotes: remotes, skipped: &skipped)),
            ("Other pins (informational)", otherPins(root: root))
        ]

        ArmadorLog.output.info("Dependency freshness report — \(root)")
        var allRows: [DependencyRow] = []
        for (title, rows) in sections {
            ArmadorLog.output.info("\(DependencyReport.renderSection(title: title, rows: rows))")
            allRows += rows
        }
        for note in skipped {
            ArmadorLog.output.info("\nskipped: \(note)")
        }
        ArmadorLog.output.info("\n\(DependencyReport.summaryLine(rows: allRows))")
        // A report, not a gate: never fail the task.
    }

    // MARK: Section 1 — mise-managed tools

    private func miseTools(root: String, skipped: inout [String]) -> [DependencyRow] {
        guard let toml = try? String(contentsOfFile: "\(root)/mise.toml", encoding: .utf8) else {
            skipped.append("mise tools: mise.toml not found")
            return []
        }
        let pinned = DependencyReport.miseToolPins(fromTOML: toml)

        // `--bump` matters: plain `mise outdated` only looks WITHIN the requested version prefix, so an
        // exact pin (swiftlint = "0.64.0") never reports the 0.65.0 that exists. It also lists tools
        // from every config file — filter to this repo's mise.toml.
        var latestByName: [String: (current: String, latest: String)] = [:]
        if let json = timeoutRun(["mise", "outdated", "--bump", "--json"], timeout: 60),
           let data = json.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] {
            for (name, info) in object {
                guard let source = info["source"] as? [String: Any],
                      (source["path"] as? String) == "\(root)/mise.toml" else {
                    continue
                }
                latestByName[name] = (info["current"] as? String ?? "?", info["latest"] as? String ?? "?")
            }
        } else {
            skipped.append("mise tools: `mise outdated --json` failed — showing pins as-is")
        }

        return pinned.map { name, version in
            if let hit = latestByName[name] {
                return DependencyRow(name: name, current: hit.current, latest: hit.latest, outdated: hit.latest != hit.current)
            }
            return DependencyRow(name: name, current: version, latest: version, outdated: false)
        }
    }

    // MARK: Section 2 — Swift packages

    private func swiftPackages(root: String, remotes: RemoteTags, skipped: inout [String]) -> [DependencyRow] {
        let path = "\(root)/Tuist/Package.resolved"
        guard let data = FileManager.default.contents(atPath: path),
              let pins = try? DependencyReport.packagePins(fromResolved: data) else {
            skipped.append("Swift packages: Tuist/Package.resolved not found or unparsable")
            return []
        }
        remotes.prefetch(pins.filter { $0.version != nil }.map(\.location))

        return pins.map { pin in
            if let version = pin.version {
                guard let latest = remotes.latest(pin.location) else {
                    return DependencyRow(
                        name: pin.identity,
                        current: version,
                        latest: "?",
                        outdated: nil,
                        note: "tag lookup failed"
                    )
                }
                let outdated = Semver(tag: version).map { $0 < latest }
                return DependencyRow(name: pin.identity, current: version, latest: latest.raw, outdated: outdated)
            }
            if let branch = pin.branch, let revision = pin.revision {
                guard let output = timeoutRun(["git", "ls-remote", pin.location, "refs/heads/\(branch)"], timeout: 12),
                      let head = output.split(separator: "\t").first.map(String.init) else {
                    return DependencyRow(
                        name: pin.identity,
                        current: "\(branch) @ \(revision.prefix(7))",
                        latest: "?",
                        outdated: nil,
                        note: "branch head lookup failed"
                    )
                }
                let behind = head != revision
                return DependencyRow(
                    name: pin.identity,
                    current: "\(branch) @ \(revision.prefix(7))",
                    latest: "\(branch) @ \(head.prefix(7))",
                    outdated: behind,
                    note: behind ? "branch moved" : "branch pin"
                )
            }
            return DependencyRow(name: pin.identity, current: "?", latest: "?", outdated: nil, note: "unrecognized pin")
        }
    }

    // MARK: Section 3 — GitHub Actions

    private func githubActions(root: String, remotes: RemoteTags, skipped: inout [String]) -> [DependencyRow] {
        let workflowsDir = "\(root)/.github/workflows"
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: workflowsDir), !files.isEmpty else {
            skipped.append("GitHub Actions: no .github/workflows directory")
            return []
        }
        var uses: Set<String> = []
        for file in files where file.hasSuffix(".yml") || file.hasSuffix(".yaml") {
            guard let text = try? String(contentsOfFile: "\(workflowsDir)/\(file)", encoding: .utf8) else {
                continue
            }
            uses.formUnion(DependencyReport.actionUses(inWorkflow: text))
        }
        remotes.prefetch(uses.map { "https://github.com/\($0.split(separator: "@")[0])" })

        return uses.sorted().map { entry in
            let pieces = entry.split(separator: "@")
            let repo = String(pieces[0])
            let ref = String(pieces[1])
            return DependencyReport.actionRow(repo: repo, ref: ref, latest: remotes.latest("https://github.com/\(repo)"))
        }
    }

    // MARK: Section 4 — other pins

    private func otherPins(root: String) -> [DependencyRow] {
        // One file, because there is one place the toolchain is pinned (mise.toml [env]) since
        // 2026-09-19 — the workflows carry no XCODE_VERSION literal any more.
        DependencyReport.otherPins(
            miseTOML: try? String(contentsOfFile: "\(root)/mise.toml", encoding: .utf8)
        )
    }
}
