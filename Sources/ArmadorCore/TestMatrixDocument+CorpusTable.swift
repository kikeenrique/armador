//
//  TestMatrixDocument+CorpusTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  § *Reference images by platform*: the committed snapshot and accessibility references of each
//  module, filed by their trailing platform slug (``ReferenceImageCorpus``).
//

import ReleaseCore

extension TestMatrixDocument {
    /// The reference-image table, its per-platform line and, when there are any, the slugs no platform of
    /// the app explains. A platform other than iOS has a column and a count only when it is one of the
    /// app's, so the page says nothing of a platform the app does not have.
    var corpusTable: String {
        typealias Slot = ReferenceImageCorpus.Slot
        let all: [(title: String, slot: Slot)] = [
            ("iOS `-ios`", .iOSComponent), ("iOS device canvas (no slug)", .iOSDevice),
            ("macOS `-macos`", .macOS), ("visionOS `-visionos`", .visionOSComponent),
            ("visionOS window (`-visionOS`)", .visionOSWindow), ("tvOS `-tvos`", .tvOS),
            ("Accessibility (iOS)", .accessibility)
        ]
        let platforms = [Platform.iOS] + [.macOS, .visionOS, .tvOS].filter(matrix.platforms.contains)
        let columns = all.filter { platforms.contains($0.slot.platform) }
        let counts = matrix.corpus.counts
        func total(_ slot: Slot) -> Int {
            counts.values.reduce(0) { $0 + ($1[slot] ?? 0) }
        }
        var lines = Self.header(["Module"] + columns.map(\.title) + ["Total"])
        for module in counts.keys.sorted() {
            let row = counts[module] ?? [:]
            lines.append(Self.row([module] + columns.map { "\(row[$0.slot] ?? 0)" } + ["\(row.values.reduce(0, +))"]))
        }
        let sum = columns.reduce(0) { $0 + total($1.slot) }
        lines.append(Self.row(["**Total**"] + columns.map { "**\(total($0.slot))**" } + ["**\(sum)**"]))
        lines.append("")
        let perPlatform = platforms.map { platform in
            let count = Slot.allCases.filter { $0.platform == platform }.reduce(0) { $0 + total($1) }
            return "\(Self.name(of: platform)) \(count)" + (platform == .iOS ? " (accessibility included)" : "")
        }
        lines.append("By platform: " + perPlatform.joined(separator: " · ") + ".")
        if let unknownSlugsLine {
            lines += ["", unknownSlugsLine]
        }
        return lines.joined(separator: "\n")
    }

    /// The line that names each slug counted as an iOS device canvas for want of a platform, with its
    /// modules and counts; nil when there is none.
    private var unknownSlugsLine: String? {
        let unknown = matrix.corpus.unknownSlugs
        guard !unknown.isEmpty else {
            return nil
        }
        let entries = unknown.keys.sorted().flatMap { module in
            (unknown[module] ?? [:]).sorted { $0.key < $1.key }.map { "`\($0.key)` in \(module) (\($0.value))" }
        }
        return "Unknown slugs, counted as iOS device canvases: " + entries.joined(separator: ", ")
            + ". Each is misspelled, or of a platform this table has no column for."
    }
}
