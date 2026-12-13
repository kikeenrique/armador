//
//  CrashesCommand.swift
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

/// `armador crashes` — this Mac's crash reports for the app a checkout builds, grouped by process and
/// signature (`reference/commands.md`). A report, not a check: exit 0 with or without crashes, unless
/// `--fail-on-crash` asks for a CI step's verdict.
///
/// It is in ``FactsAccess/commandsWithoutFacts``: with `--bundle-id` / `--process` it reads no fact, so it
/// also works outside an app; without them it loads the facts itself and stops as any command does when
/// they are missing.
struct CrashesCommand: AsyncParsableCommand {
    /// What one pass over the report folders found: the reports in the window, the files that did not
    /// read, and the `.crash` files, which are counted only.
    private struct Reading {
        let reports: [CrashReport]
        let unreadable: Int
        let notRead: Int
    }

    static let configuration = CommandConfiguration(
        commandName: "crashes",
        abstract: "Summarise this Mac's crash reports for the app in play (macOS; a report, exit 0)."
    )

    @Option(name: .customLong("scheme"), help: "The scheme whose apps and extensions to look for (default: the app's).")
    var scheme: String?

    @Option(name: .customLong("bundle-id"), help: "A bundle identifier to look for, instead of the facts' (repeatable).")
    var bundleIdentifiers: [String] = []

    @Option(name: .customLong("process"), help: "A process name to look for, instead of the facts' (repeatable).")
    var processes: [String] = []

    @Option(name: .customLong("since"), help: "How far back to look: <n>m, <n>h or <n>d.")
    var since: String = "24h"

    @Option(name: .customLong("limit"), help: "Frames of the faulting thread shown per group.")
    var limit: Int = 5

    @Flag(name: .customLong("simulator-services"),
          help: "Also summarise crashes of other processes that ran inside a simulator.")
    var simulatorServices: Bool = false

    @Flag(name: .long, help: "Emit JSON instead of lines.")
    var json: Bool = false

    @Flag(name: .customLong("fail-on-crash"), help: "Exit 1 when the app has a crash in the window.")
    var failOnCrash: Bool = false

    /// The `.ips` reports of `~/Library/Logs/DiagnosticReports` and its `Retired` folder written since
    /// `notBefore`, the files that did not read, and the `.crash` files, which are counted only.
    private static func read(notBefore: Date) -> Reading {
        let manager = FileManager.default
        let home = manager.homeDirectoryForCurrentUser.path
        let folder = manager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports")
        var reports: [CrashReport] = []
        var unreadable = 0
        var notRead = 0
        for directory in [folder, folder.appendingPathComponent("Retired")] {
            let files = (try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            for file in files {
                switch file.pathExtension {
                case "crash":
                    notRead += 1
                case "ips":
                    guard let text = try? String(contentsOf: file, encoding: .utf8) else {
                        unreadable += 1
                        continue
                    }
                    do {
                        if let report = try CrashReport.decode(text, homeDirectory: home, notBefore: notBefore) {
                            reports.append(report)
                        }
                    } catch {
                        unreadable += 1
                    }
                default:
                    continue
                }
            }
        }
        return Reading(reports: reports, unreadable: unreadable, notRead: notRead)
    }

    func validate() throws {
        guard CrashWindow(since) != nil else {
            throw ValidationError("--since: '\(since)' is not <n>m, <n>h or <n>d")
        }
        guard limit >= 0 else {
            throw ValidationError("--limit: must be 0 or more")
        }
    }

    func run() async throws {
        #if os(macOS)
            guard let window = CrashWindow(since) else {
                throw ValidationError("--since: '\(since)' is not <n>m, <n>h or <n>d")
            }
            let (identifiers, names) = try target()
            let start = window.start(now: Date())
            let reading = Self.read(notBefore: start)
            let digest = CrashDigest(reports: reading.reports,
                                     bundleIdentifiers: identifiers,
                                     processes: names,
                                     window: window,
                                     since: start,
                                     includeSimulatorServices: simulatorServices,
                                     frameLimit: limit,
                                     unreadable: reading.unreadable,
                                     notRead: reading.notRead)
            if json {
                // `--json` is for a program to read: a raw `print`, never the logger's timestamped lines.
                try print(digest.jsonReport())
            } else {
                for line in digest.lines() {
                    ArmadorLog.output.info("\(line)")
                }
            }
            if failOnCrash, digest.appCrashCount > 0 {
                throw ExitCode(1)
            }
        #else
            ArmadorLog.output.info("crashes reads macOS crash reports; there are none to read here")
        #endif
    }

    /// The bundle identifiers and process names to look for: the options when given, else what the
    /// scheme installs, from the gathered facts.
    private func target() throws -> (bundleIdentifiers: [String], processes: [String]) {
        if !bundleIdentifiers.isEmpty || !processes.isEmpty {
            return (bundleIdentifiers, processes)
        }
        try FactsAccess.stopUnlessServed(command: "crashes without --process or --bundle-id")
        let facts = try FactsAccess.facts()
        let schemeName = scheme ?? facts.defaultScheme
        guard facts.scheme(named: schemeName) != nil else {
            throw ValidationError("--scheme: no scheme '\(schemeName)' (known: \(facts.schemeNames.joined(separator: ", ")))")
        }
        let identifiers = facts.installedBundleIdentifiers(ofScheme: schemeName)
        guard !identifiers.isEmpty else {
            throw ValidationError("scheme '\(schemeName)' installs no app; name one with --bundle-id or --process")
        }
        return (identifiers, [])
    }
}
