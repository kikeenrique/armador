//
//  CodeSplitTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("CodeSplit")
struct CodeSplitTests {
    @Test("totals files and lines into the bucket each path classifies to")
    func aggregate() {
        // Given: one entry per bucket, plus a second production file.
        let entries: [(path: String, lines: Int)] = [
            ("Projects/DesignSystem/Sources/Chip.swift", 100),
            ("Projects/DesignSystem/Sources/Tag.swift", 50),
            ("Projects/DesignSystem/Tests/ChipTests.swift", 30),
            ("Projects/tools/Armador/Sources/armador/Armador.swift", 20)
        ]

        // When: they are aggregated.
        let split = CodeSplit.aggregate(entries)

        // Then: each bucket carries its own file and line totals.
        #expect(split[.production] == CodeSplit(files: 2, lines: 150))
        #expect(split[.tests] == CodeSplit(files: 1, lines: 30))
        #expect(split[.tooling] == CodeSplit(files: 1, lines: 20))
    }

    @Test("every category is present even with no entries at all")
    func emptyInput() {
        // Given/When: nothing to aggregate.
        let split = CodeSplit.aggregate([])

        // Then: three keys, each zero — a caller never has to read a missing key as "not measured".
        #expect(split.count == SwiftFileCategory.allCases.count)
        for category in SwiftFileCategory.allCases {
            #expect(split[category] == .empty, "\(category.rawValue)")
        }
    }

    @Test("nothing is lost: the buckets sum back to the input")
    func totalsArePreserved() {
        // Given: a mixed list including a path that matches no rule.
        let entries: [(path: String, lines: Int)] = [
            ("Projects/Application/Sources/App.swift", 11),
            ("Projects/Application/UITests/Flow.swift", 22),
            ("Tuist/Package.swift", 33),
            ("odd/Stray.swift", 44)
        ]

        // When: aggregated.
        let split = CodeSplit.aggregate(entries)

        // Then: the totals match the input exactly — the partition loses no file and no line.
        #expect(split.values.reduce(0) { $0 + $1.files } == entries.count)
        #expect(split.values.reduce(0) { $0 + $1.lines } == 110)
    }
}
