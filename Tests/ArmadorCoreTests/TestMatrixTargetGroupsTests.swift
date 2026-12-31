//
//  TestMatrixTargetGroupsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("TestMatrix — the table of targets by kind, one row per group of targets that build alike")
struct TestMatrixTargetGroupsTests {
    private static let phoneAndMac = ["mac", "iPad", "iPhone"]
    private static let versions = ["iOS": "26.0", "macOS": "26.0", "watchOS": "26.0"]

    /// The cells every row of a phone and Mac target ends with, and those of a row with the kind's own values.
    private static let phoneAndMacCells = "iPhone, iPad, Mac | iOS 26.0 · macOS 26.0 | "
        + "iOS 27.0 simulator (iPhone 17 Pro) · macOS on the host Mac (no simulator)"
    private static let watchTestedOn = "watchOS 12.0 simulator (Apple Watch), paired with an iPhone"
    private static let kindCells = "Mac, iPhone, iPad, Apple Watch | iOS 26.0 · macOS 26.0 · watchOS 26.0 | "
        + "iOS 27.0 simulator (iPhone 17 Pro) · macOS on the host Mac (no simulator) · \(watchTestedOn)"

    /// Every kind's call names every destination of the app, the Mac first.
    private static var manifests: [String: String] {
        let calls = TestKind.allCases.map { kind in
            """
            target(name: \(kind.targetNameProperty),
                   destinations: [.mac, .iPhone, .iPad, .appleWatch],
                   deploymentTargets: .multiplatform(iOS: "26.0", macOS: "26.0", watchOS: "26.0"))
            """
        }
        return ["Helpers/Module+Tests.swift": calls.joined(separator: "\n")]
    }

    private static func target(_ module: String,
                               _ destinations: [String],
                               _ versions: [String: String] = versions) -> GatheredTarget {
        GatheredTarget(name: "\(module)Tests",
                       product: "unit_tests",
                       destinations: destinations,
                       deploymentTargets: versions)
    }

    /// The table of an app whose `modules` each hold one plain unit test and one tagged `.live`; the Logic
    /// plan runs the first, the Contract plan the second.
    private static func table(modules: [String], targets: [GatheredTarget]) -> String {
        let sources = modules
            .map { ("Projects/\($0)/Tests/\($0)Tests.swift", "@Test func a() {}\n@Test(.tags(.live)) func b() {}") }
        let entries = { (filter: String) in
            modules.map { #"{"target": {"name": "\#($0)Tests"}, "\#(filter)": {"tags": [".live"]}}"# }.joined(separator: ", ")
        }
        let matrix = TestMatrix(sources: Dictionary(uniqueKeysWithValues: sources),
                                manifests: manifests,
                                plans: [
                                    "Logic": "{\"testTargets\": [\(entries("skippedTags"))]}",
                                    "Contract": "{\"testTargets\": [\(entries("selectedTags"))]}"
                                ],
                                miseToml: """
                                SIM_OS_VERSION = "27.0"
                                SIM_DEVICE_TYPE_IOS = "iPhone 17 Pro"
                                SIM_OS_VERSION_WATCHOS = "12.0"
                                SIM_DEVICE_TYPE_WATCHOS = "Apple Watch"
                                """,
                                referenceImages: [],
                                platforms: [.iOS, .macOS, .watchOS],
                                targets: targets)
        #expect(matrix.problems.isEmpty, "\(matrix.problems)")
        return TestMatrixDocument(matrix: matrix).targetsTable
    }

    /// The table's rows for `kind`, without the closing plan cell.
    private static func rows(_ kind: String, in table: String) -> [String] {
        table.split(separator: "\n")
            .filter { $0.hasPrefix("| \(kind) |") }
            .map { $0.split(separator: "|").dropLast().joined(separator: "|").trimmingCharacters(in: .whitespaces) }
    }

    @Test("two groups of a kind give two rows, each with its own destinations, lowest systems and simulators")
    func twoGroups() {
        // Given: two unit targets for the phone, the tablet and the Mac, dumped in another order, and one
        // for the watch with a lowest system of its own.
        let table = Self.table(modules: ["Alpha", "Beta", "Watch"], targets: [
            Self.target("Alpha", Self.phoneAndMac),
            Self.target("Beta", Self.phoneAndMac.reversed()),
            Self.target("Watch", ["appleWatch"], ["watchOS": "11.0"])
        ])

        // When/Then: the larger group keeps the pattern, the smaller names its target, both in the fixed
        // platform order, and each row carries the kind's plan.
        #expect(Self.rows("Unit", in: table) == [
            "Unit | `<Module>Tests` | 2 | \(Self.phoneAndMacCells)",
            "Unit | `WatchTests` | 1 | Apple Watch | watchOS 11.0 | \(Self.watchTestedOn)"
        ])
        #expect(table.components(separatedBy: "| `Logic` (skips `.live`) |").count == 3)
    }

    @Test("a tag-selecting plan's row splits the same way, each part naming the targets it covers")
    func taggedPlanGroups() {
        // Given: the same shape of app, whose Contract plan selects one tag on every target.
        let table = Self.table(modules: ["Alpha", "Beta", "Watch"], targets: [
            Self.target("Alpha", Self.phoneAndMac),
            Self.target("Beta", Self.phoneAndMac),
            Self.target("Watch", ["appleWatch"])
        ])

        // When/Then: one row per group, with the group's count and values.
        #expect(Self.rows("Contract", in: table) == [
            "Contract | the tests tagged `.live` in `AlphaTests`, `BetaTests` | 2 | \(Self.phoneAndMacCells)",
            "Contract | the tests tagged `.live` in `WatchTests` | 1 | Apple Watch | watchOS 26.0 | \(Self.watchTestedOn)"
        ])
    }

    @Test("a kind whose targets agree keeps its single row, as the kind's call writes it")
    func agreeingTargets() {
        // Given: two targets with the kind's destinations, each dumped in an order of its own.
        let modules = ["Alpha", "Beta"]
        let table = Self.table(modules: modules, targets: [
            Self.target("Alpha", ["appleWatch", "iPad", "iPhone", "mac"]),
            Self.target("Beta", ["iPhone", "mac", "appleWatch", "iPad"])
        ])

        // When/Then: the whole table is the one the kind's call alone gives, byte for byte.
        #expect(table == Self.table(modules: modules, targets: []))
        #expect(table == """
        | Kind | Test target | Modules | Destinations | Minimum OS (deployment target) | Tested on (simulator OS) | Plan |
        | --- | --- | --- | --- | --- | --- | --- |
        | Unit | `<Module>Tests` | 2 | \(Self.kindCells) | `Logic` (skips `.live`) |
        | Contract | the tests tagged `.live` in `AlphaTests`, `BetaTests` | 2 | \(Self.kindCells) | `Contract` (selects `.live`) |
        """)
    }

    @Test("a target the gathered facts do not hold is grouped by its kind's call")
    func absentTarget() {
        // Given: a gathered watch target beside two targets the facts do not hold.
        let table = Self.table(modules: ["Alpha", "Beta", "Watch"], targets: [Self.target("Watch", ["appleWatch"])])

        // When/Then: the two take the kind's destinations, systems and simulators, in the fixed order.
        let cells = Self.kindCells.replacingOccurrences(of: "Mac, iPhone, iPad,", with: "iPhone, iPad, Mac,")
        #expect(Self.rows("Unit", in: table) == [
            "Unit | `<Module>Tests` | 2 | \(cells)",
            "Unit | `WatchTests` | 1 | Apple Watch | watchOS 26.0 | \(Self.watchTestedOn)"
        ])
    }

    @Test("targets that differ only in their lowest system are two groups")
    func lowestSystemSplits() {
        // Given: three targets of the same destinations, one with a higher lowest system.
        let table = Self.table(modules: ["Alpha", "Beta", "Gamma"], targets: [
            Self.target("Alpha", ["mac"], ["macOS": "27.0"]),
            Self.target("Beta", ["mac"]),
            Self.target("Gamma", ["mac"])
        ])

        // When/Then: the page says which one it is.
        let testedOn = "macOS on the host Mac (no simulator)"
        #expect(Self.rows("Unit", in: table) == [
            "Unit | `<Module>Tests` | 2 | Mac | macOS 26.0 | \(testedOn)",
            "Unit | `AlphaTests` | 1 | Mac | macOS 27.0 | \(testedOn)"
        ])
    }

    @Test("between groups of one size, the one with more platforms leads, then the first by name")
    func ties() {
        // Given: one target for the watch, one for the phone and the Mac, and one for the Mac, one of each.
        let table = Self.table(modules: ["Alpha", "Beta", "Gamma"], targets: [
            Self.target("Alpha", ["appleWatch"]),
            Self.target("Beta", ["mac"]),
            Self.target("Gamma", Self.phoneAndMac)
        ])

        // When/Then: the two platforms lead under the pattern, and the others follow by name.
        #expect(Self.rows("Unit", in: table).map { $0.split(separator: "|")[1].trimmingCharacters(in: .whitespaces) }
            == ["`<Module>Tests`", "`AlphaTests`", "`BetaTests`"])
    }

    @Test("a smaller group of more than three targets names three and counts the rest")
    func longGroup() {
        // Given: six targets for the Mac and five for the watch.
        let mac = ["A", "B", "C", "D", "E", "F"]
        let watch = ["V", "W", "X", "Y", "Z"]
        let table = Self.table(modules: mac + watch,
                               targets: mac.map { Self.target($0, ["mac"]) } + watch.map { Self.target($0, ["appleWatch"]) })

        // When/Then: the first three by name are shown, and the count is the group's.
        #expect(table.contains("| Unit | `VTests`, `WTests`, `XTests` and 2 more | 5 | Apple Watch |"), "\(table)")
    }
}
