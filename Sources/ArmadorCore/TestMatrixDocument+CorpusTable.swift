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

extension TestMatrixDocument {
    /// The reference-image table and its per-platform line.
    var corpusTable: String {
        typealias Slot = ReferenceImageCorpus.Slot
        let columns: [(title: String, slot: Slot)] = [
            ("iOS `-ios`", .iOSComponent), ("iOS device canvas (no slug)", .iOSDevice),
            ("macOS `-macos`", .macOS), ("visionOS `-visionos`", .visionOSComponent),
            ("visionOS window (`-visionOS`)", .visionOSWindow), ("Accessibility (iOS)", .accessibility)
        ]
        var lines = Self.header(["Module"] + columns.map(\.title) + ["Total"])
        let counts = matrix.corpus.counts
        func total(_ slot: Slot) -> Int {
            counts.values.reduce(0) { $0 + ($1[slot] ?? 0) }
        }
        for module in counts.keys.sorted() {
            let row = counts[module] ?? [:]
            lines.append(Self.row([module] + columns.map { "\(row[$0.slot] ?? 0)" } + ["\(row.values.reduce(0, +))"]))
        }
        let all = Slot.allCases.reduce(0) { $0 + total($1) }
        lines.append(Self.row(["**Total**"] + columns.map { "**\(total($0.slot))**" } + ["**\(all)**"]))
        lines.append("")
        let iOS = total(.iOSComponent) + total(.iOSDevice) + total(.accessibility)
        lines.append("By platform: iOS \(iOS) (accessibility included) · macOS \(total(.macOS)) · visionOS "
            + "\(total(.visionOSComponent) + total(.visionOSWindow)).")
        return lines.joined(separator: "\n")
    }
}
