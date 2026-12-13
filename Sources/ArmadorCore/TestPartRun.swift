//
//  TestPartRun.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One `armador test` run inside a part of a test-parts group: one plan on one `--device`, whole or
/// narrowed to the tests its selectors name, out of the group's one test-products bundle
/// (`specs/build-and-commands.md` § Tests, *`test-parts`*).
///
/// Read from the repository's parts file (``TestPartsFile``); armador knows no plan or test of its own.
public struct TestPartRun: Decodable, Equatable, Sendable {
    /// The keys of the run's JSON object.
    private enum CodingKeys: String, CodingKey {
        case label
        case plan
        case device
        case erase
        case recordSnapshots
        case onlyTesting
    }

    /// The `--label` the run is given — the lane's own (`UITests-iOS`, `Snapshot`), or a label of its
    /// own for a narrowed run; armador adds the device's suffix, so the files are named by ``runLabel``.
    public let label: String
    /// The test plan the run forwards as `-testPlan`.
    public let plan: String
    /// The `--device` value (a ``TestDevice`` raw value); `iphone` when the file leaves it out.
    public let device: String
    /// How the device is cleaned right before this run: not at all (the default), the app reset in place on
    /// the booted device (`erase: true`), or a shutdown and factory erase (`erase: "device"`).
    public let erase: TestPartReset
    /// The run's `--record-snapshots` mode (a ``SnapshotRecordMode`` raw value), or nil for none.
    public let recordSnapshots: String?
    /// The tests the run is narrowed to, each forwarded as `-only-testing:<selector>`
    /// (`<Target>[/<Class>[/<method>]]`); empty, the default, runs the whole plan.
    public let onlyTesting: [String]

    /// Whether the run takes its whole plan: no selector narrows it.
    public var isWholePlan: Bool {
        onlyTesting.isEmpty
    }

    /// The device, or nil when ``device`` names none (a rule of ``TestPartsFile/problems``).
    public var testDevice: TestDevice? {
        TestDevice(rawValue: device)
    }

    /// The label the run's bundle, log, summary and record are named by: ``label`` with the device's
    /// suffix, exactly as `armador test --device` derives it (`UITests-iOS-DuoCover`).
    public var runLabel: String {
        testDevice?.label(base: label) ?? label
    }

    /// The `mise.toml` `[env]` variable naming the model of the simulator the run lands on — the
    /// simulator's identity, since each worktree has one simulator per model: the Duo's two displays
    /// share one. Nil for an unknown device.
    public var simulatorVariable: String? {
        testDevice?.display.deviceTypeVariable
    }

    /// A run with every field given.
    public init(label: String,
                plan: String,
                device: String = TestDevice.iPhone.rawValue,
                erase: TestPartReset = .none,
                recordSnapshots: String? = nil,
                onlyTesting: [String] = []) {
        self.label = label
        self.plan = plan
        self.device = device
        self.erase = erase
        self.recordSnapshots = recordSnapshots
        self.onlyTesting = onlyTesting
    }

    /// Decodes a run; the optional keys default to the iPhone, no reset, nil and no selector.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        label = try container.decode(String.self, forKey: .label)
        plan = try container.decode(String.self, forKey: .plan)
        device = try container.decodeIfPresent(String.self, forKey: .device) ?? TestDevice.iPhone.rawValue
        erase = try container.decodeIfPresent(TestPartReset.self, forKey: .erase) ?? .none
        recordSnapshots = try container.decodeIfPresent(String.self, forKey: .recordSnapshots)
        onlyTesting = try container.decodeIfPresent([String].self, forKey: .onlyTesting) ?? []
    }

    /// The `armador test` arguments of this run, after the subcommand name: the platform and `scheme`,
    /// the label and device, the recording mode, the caller's `forwarded` options, the plan, then one
    /// `-only-testing:` per selector — which also arms armador's 0-test tripwire for the run.
    ///
    /// - Parameters:
    ///   - scheme: The scheme every run takes (``TestPartsFile/scheme``).
    ///   - forwarded: Options the caller gave the whole group (`--without-building`, …), verbatim.
    /// - Returns: The child's argv, without the program and the `test` subcommand.
    public func testArguments(scheme: String, forwarded: [String]) -> [String] {
        var arguments = ["ios", scheme, "--label", label, "--device", device]
        if let recordSnapshots {
            arguments.append("--record-snapshots=\(recordSnapshots)")
        }
        arguments += forwarded
        arguments += ["-testPlan", plan]
        arguments += onlyTesting.map { "-only-testing:\($0)" }
        return arguments
    }
}
