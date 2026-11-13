//
//  TestPartsFileRepositoryTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// The repository's `TestParts.json` holds the shape the owner chose: every group runs the whole iOS
/// `UITests` plan on every device `armador test --device` knows, under the UI lane's own labels, the
/// Duo's two displays one after the other on its one simulator, and the reference plans only verify,
/// on the canonical iPhone (`specs/testing-strategy.md` § UI-test lane). A device added to
/// ``TestDevice`` without a run here, or a run dropped from a group, makes this suite red.
///
/// It lives in armador's package because `test-armador` needs no generated project.
@Suite("TestParts.json runs the UITests plan on every iOS device")
struct TestPartsFileRepositoryTests {
    /// The UI lane's `--label` on iOS (`mise/tasks/test-uitests`), which `--device` suffixes.
    private static let uiLabel = "UITests-iOS"
    private static let uiPlan = "UITests"

    /// The repository root, climbed from this file:
    /// `…/Projects/tools/Armador/Tests/ArmadorCoreTests/<this>`.
    private static var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .deletingLastPathComponent() // tools
            .deletingLastPathComponent() // Projects
            .deletingLastPathComponent() // repository root
    }

    private static func partsFile() throws -> TestPartsFile {
        let url = repositoryRoot.appendingPathComponent("TestParts.json")
        return try TestPartsFile.decode(Data(contentsOf: url), path: "TestParts.json")
    }

    @Test("the parts file breaks none of armador's rules")
    func fileIsValid() throws {
        // Given/When: the repository's parts file.
        let parts = try Self.partsFile()

        // Then: armador would run every group of it.
        #expect(!parts.groups.isEmpty)
        #expect(parts.problems.isEmpty, "\(parts.problems)")
    }

    @Test("every group runs the whole UITests plan once on every iOS device, under the UI lane's label")
    func everyDeviceRunsTheUIPlan() throws {
        // Given: every group of the file.
        for group in try Self.partsFile().groups {
            // When: its UITests runs are collected by device.
            let uiRuns = group.runs.filter { $0.plan == Self.uiPlan }

            // Then: each device has exactly one, labelled as `mise run test-uitests --device` labels it.
            for device in TestDevice.allCases {
                let runs = uiRuns.filter { $0.testDevice == device }
                #expect(runs.count == 1, "group '\(group.name)': \(runs.count) UITests runs on \(device.rawValue), want 1")
                #expect(runs.allSatisfy { $0.runLabel == device.label(base: Self.uiLabel) },
                        "group '\(group.name)': the \(device.rawValue) run must be labelled \(device.label(base: Self.uiLabel))")
            }
        }
    }

    @Test("the Duo's cover runs first and erases; its inner run follows on the same device without an erase")
    func duoRunsInOrder() throws {
        // Given: every group's Duo part.
        for group in try Self.partsFile().groups {
            let duo = try #require(group.parts.first { $0.runs.contains { $0.testDevice == .duoCover } },
                                   "group '\(group.name)' has no Duo part")

            // When: its runs' devices are read in order.
            let devices = duo.runs.compactMap(\.testDevice)

            // Then: cover then inner, the erase only before the cover, so the fold after an erase is
            // crossed once (gotchas § *After an erase and boot, the iPhone Duo can refuse to switch displays*).
            #expect(devices == [.duoCover, .duoInner], "group '\(group.name)': \(devices)")
            #expect(duo.runs.map(\.erase) == [true, false], "group '\(group.name)'")
        }
    }

    @Test("every UITests run starts on an erased device, and every reference run only verifies")
    func lanesKeepTheirGuarantees() throws {
        // Given: every run of every group.
        for group in try Self.partsFile().groups {
            for (part, run) in group.parts.flatMap({ part in part.runs.map { (part, $0) } }) {
                // When/Then: a UITests run is erased first, or follows its part's erased run directly
                // (the Duo's inner display); a recording mode is `never`, as the strict lanes pass.
                if run.plan == Self.uiPlan, !run.erase {
                    let index = try #require(part.runs.firstIndex(of: run))
                    #expect(index > 0 && part.runs[index - 1].erase && part.runs[index - 1].plan == Self.uiPlan,
                            "group '\(group.name)': \(run.runLabel) runs on a device nobody erased")
                }
                if let mode = run.recordSnapshots {
                    #expect(mode == "never", "group '\(group.name)': \(run.runLabel) records (\(mode))")
                }
            }
        }
    }
}
