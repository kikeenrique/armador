//
//  TestPartsFileRepositoryTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// The repository's `TestParts.json` holds the shape the owner chose: the local `ui-devices` group runs
/// the whole iOS `UITests` plan on every device `armador test --device` knows, the Duo's two displays one
/// after the other on its one simulator; the CI group `ios-job` runs it on exactly the iPhone and the
/// iPad; every run carries the UI lane's own label, and the reference plans only verify, on the canonical
/// iPhone (`specs/testing-strategy.md` § UI-test lane). A device added to ``TestDevice`` without a run in
/// `ui-devices`, a device dropped from or added to a group, or a group not named here makes this suite red.
///
/// It lives in armador's package because `test-armador` needs no generated project.
@Suite("TestParts.json runs the UITests plan on every iOS device")
struct TestPartsFileRepositoryTests {
    /// The UI lane's `--label` on iOS (`mise/tasks/test-uitests`), which `--device` suffixes.
    private static let uiLabel = "UITests-iOS"
    private static let uiPlan = "UITests"
    /// The devices each group runs the UITests plan on: the local `ui-devices` group every device
    /// `--device` knows, so a device added to ``TestDevice`` without a run is red; `ios-job`, the shape
    /// meant for the iOS CI job, exactly the iPhone and the iPad (the owner's choice; three at once lost
    /// tests to host load, FEAT-0076.87).
    private static let devicesByGroup: [String: Set<TestDevice>] = [
        "ui-devices": Set(TestDevice.allCases),
        "ios-job": [.iPhone, .iPad]
    ]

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

    @Test("the file's groups are exactly the groups whose devices this suite names")
    func everyGroupIsNamedHere() throws {
        // Given/When: the file's group names.
        let names = try Set(Self.partsFile().groups.map(\.name))

        // Then: a group added without stating its devices here is red.
        #expect(names == Set(Self.devicesByGroup.keys))
    }

    @Test("each group runs the whole UITests plan once on exactly its devices, under the UI lane's label")
    func everyDeviceRunsTheUIPlan() throws {
        // Given: every group of the file and the devices it must cover.
        for group in try Self.partsFile().groups {
            let expected = try #require(Self.devicesByGroup[group.name], "group '\(group.name)' names no devices here")

            // When: its UITests runs are collected by device.
            let uiRuns = group.runs.filter { $0.plan == Self.uiPlan }

            // Then: each expected device has exactly one, labelled as `mise run test-uitests --device`
            // labels it, and no other device has any.
            for device in TestDevice.allCases {
                let runs = uiRuns.filter { $0.testDevice == device }
                let want = expected.contains(device) ? 1 : 0
                let label = device.label(base: Self.uiLabel)
                #expect(runs.count == want,
                        "group '\(group.name)': \(runs.count) UITests runs on \(device.rawValue), want \(want)")
                #expect(runs.allSatisfy { $0.runLabel == label },
                        "group '\(group.name)': the \(device.rawValue) run must be labelled \(label)")
            }
        }
    }

    @Test("the Duo's cover runs first and erases; its inner run follows on the same device without an erase")
    func duoRunsInOrder() throws {
        // Given: the Duo part of every group that runs the Duo.
        for group in try Self.partsFile().groups where Self.devicesByGroup[group.name]?.contains(.duoCover) == true {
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
