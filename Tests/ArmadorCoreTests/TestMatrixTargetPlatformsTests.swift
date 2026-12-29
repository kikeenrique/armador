//
//  TestMatrixTargetPlatformsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("TestMatrix — two targets of one kind that build for different platforms")
struct TestMatrixTargetPlatformsTests {
    /// A platform only the second target builds for, with its Tuist destination and its simulator pins.
    struct Other: CustomTestStringConvertible, Sendable {
        let platform: Platform
        let destination: String
        let pins: String

        var testDescription: String {
            platform.rawValue
        }
    }

    private static let others = [
        Other(platform: .watchOS,
              destination: "appleWatch",
              pins: "SIM_OS_VERSION_WATCHOS = \"12.0\"\nSIM_DEVICE_TYPE_WATCHOS = \"Apple Watch\""),
        Other(platform: .tvOS,
              destination: "appleTv",
              pins: "SIM_OS_VERSION_TVOS = \"27.0\"\nSIM_DEVICE_TYPE_TVOS = \"Apple TV 4K (3rd generation)\""),
        Other(platform: .visionOS, destination: "appleVision", pins: "SIM_DEVICE_TYPE_VISIONOS = \"Apple Vision Pro\"")
    ]

    private static let sources = [
        "Projects/Example/Tests/ExampleTests.swift": """
        @Test func one() {}
        @Test func two() {}
        @Test func three() {}
        """,
        "Projects/ExampleWatch/Tests/ExampleWatchTests.swift": "@Test func other() {}"
    ]

    private static let plans = [
        "Logic": #"{"testTargets": [{"target": {"name": "ExampleTests"}}, {"target": {"name": "ExampleWatchTests"}}]}"#
    ]

    /// Every kind's call names every destination of the app, as a helper shared by both modules does.
    private static func manifests(_ other: Other) -> [String: String] {
        let calls = TestKind.allCases.map { kind in
            """
            target(name: \(kind.targetNameProperty),
                   destinations: [.iPhone, .mac, .\(other.destination)],
                   deploymentTargets: .iOS("26.0"))
            """
        }
        return ["Helpers/Module+Tests.swift": calls.joined(separator: "\n")]
    }

    private static func matrix(_ other: Other, targets: [GatheredTarget]) -> TestMatrix {
        TestMatrix(sources: sources,
                   manifests: manifests(other),
                   plans: plans,
                   miseToml: "SIM_OS_VERSION = \"27.0\"\nSIM_DEVICE_TYPE_IOS = \"iPhone 17 Pro\"\n" + other.pins,
                   referenceImages: [],
                   platforms: [.iOS, .macOS, other.platform],
                   targets: targets)
    }

    private static func targets(_ other: Other) -> [GatheredTarget] {
        [
            GatheredTarget(name: "ExampleTests", product: "unit_tests", destinations: ["iPhone", "mac"]),
            GatheredTarget(name: "ExampleWatchTests", product: "unit_tests", destinations: [other.destination])
        ]
    }

    @Test("a target's tests count only on the platforms that target builds for", arguments: others)
    func runsPerTarget(other: Other) {
        // Given: one unit target of three tests for iOS and macOS, and one of a single test for the other platform.
        let matrix = Self.matrix(other, targets: Self.targets(other))

        // When: the table of what runs where is rendered.
        let runs = TestMatrixDocument(matrix: matrix).runsTable

        // Then: each platform counts the tests of the targets that build for it, out of the four declared.
        #expect(matrix.problems.isEmpty, "\(matrix.problems)")
        #expect(runs.contains("| Unit — `Logic` plan | 3 / 4 | 3 / 4 | 1 / 4 |"), "\(runs)")
    }

    @Test("each target that builds for fewer platforms than the app has its own row of scoped tests", arguments: others)
    func scopedRowPerTarget(other: Other) {
        // Given: the same two targets, neither of which builds for every platform of the app.
        let matrix = Self.matrix(other, targets: Self.targets(other))

        // When: the table of tests that don't run on every platform is rendered.
        let scoped = TestMatrixDocument(matrix: matrix).scopedTable

        // Then: one row per target, ticking its own platforms and saying that its destinations are its own.
        let why = "| — | the target's own destinations |"
        #expect(scoped.contains("| Unit | Example | `ExampleTests` (3 tests) | ✓ | ✓ | — \(why)"), "\(scoped)")
        #expect(scoped.contains("| Unit | ExampleWatch | `ExampleWatchTests` (1 test) | — | — | ✓ \(why)"), "\(scoped)")
    }

    @Test("--check refuses a page that counts a kind's tests on every platform of the kind")
    func checkFollowsTheTargets() {
        // Given: a page written from the kind's destinations alone, and one from each target's own.
        let writer = MarkdownGeneratedSections(banner: MarkdownGeneratedSections.banner(command: TestMatrixDocument.command))
        let empty = TestMatrixDocument.headings.joined(separator: "\n\n") + "\n"
        let other = Self.others[0]
        let byKind = TestMatrixDocument(matrix: Self.matrix(other, targets: [])).sections
        let byTarget = TestMatrixDocument(matrix: Self.matrix(other, targets: Self.targets(other))).sections

        // When/Then: compared with a measurement per target, the first drifts and the second matches.
        #expect(!writer.check(byTarget, in: writer.write(byKind, into: empty).text).isEmpty)
        #expect(writer.check(byTarget, in: writer.write(byTarget, into: empty).text).isEmpty)
    }

    @Test("a target the gathered facts do not hold counts on its kind's destinations")
    func unknownTargetFollowsItsKind() {
        // Given: no gathered target.
        let matrix = Self.matrix(Self.others[0], targets: [])

        // When/Then: every test counts wherever the kind's call builds.
        let runs = TestMatrixDocument(matrix: matrix).runsTable
        #expect(runs.contains("| Unit — `Logic` plan | 4 / 4 | 4 / 4 | 4 / 4 |"), "\(runs)")
    }
}
