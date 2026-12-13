//
//  TestPartsFileTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `armador test-parts`' reading of a parts file: the defaults, every rule ``TestPartsFile/problems``
/// enforces, the group lookup, and the argv each run's `armador test` child gets.
@Suite("TestPartsFile — decoding, rules, group lookup, each run's armador test line")
struct TestPartsFileTests {
    private static let validJSON = """
    {
      "scheme": "Scheme-Tests",
      "groups": [
        { "name": "devices", "parts": [
          { "name": "phone", "runs": [ { "label": "UI", "plan": "UI", "erase": true } ] },
          { "name": "duo", "runs": [
            { "label": "UI", "plan": "UI", "device": "duo-cover", "erase": true },
            { "label": "UI", "plan": "UI", "device": "duo-inner" }
          ] }
        ] },
        { "name": "with-pixels", "parts": [
          { "name": "phone", "runs": [
            { "label": "Pixels", "plan": "Pixels", "recordSnapshots": "never" },
            { "label": "UI", "plan": "UI", "erase": true }
          ] },
          { "name": "tablet", "runs": [ { "label": "UI", "plan": "UI", "device": "ipad" } ] }
        ] }
      ]
    }
    """

    private func decode(_ json: String) throws -> TestPartsFile {
        try TestPartsFile.decode(Data(json.utf8), path: "Parts.json")
    }

    /// A one-group file of `parts`, for the rule tests.
    private func file(_ parts: [TestPart], scheme: String = "Scheme-Tests") -> TestPartsFile {
        TestPartsFile(scheme: scheme, groups: [TestPartsGroup(name: "group", parts: parts)])
    }

    @Test("a valid file decodes, the optional keys default to the iPhone, false and nil, and it breaks no rule")
    func decodesWithDefaults() throws {
        // Given/When: the valid file decoded.
        let parts = try decode(Self.validJSON)

        // Then: both groups are read in order, the defaults filled, the labels suffixed per device, and
        // no problem reported (a label repeated in another group is another shape of the same run).
        #expect(parts.scheme == "Scheme-Tests")
        #expect(parts.groups.map(\.name) == ["devices", "with-pixels"])
        let pixels = try #require(parts.groups.last?.parts.first?.runs.first)
        #expect(pixels == TestPartRun(label: "Pixels", plan: "Pixels", recordSnapshots: "never"))
        #expect(pixels.device == "iphone" && pixels.erase == .none)
        #expect(parts.groups.first?.runs.map(\.runLabel) == ["UI", "UI-DuoCover", "UI-DuoInner"])
        #expect(parts.problems.isEmpty, "\(parts.problems)")
    }

    @Test("a file that is not the parts shape is unreadable, naming its path")
    func unreadable() {
        // Given/When/Then: a run without its plan fails to decode, with the path in the error.
        #expect {
            try decode(
                #"{ "scheme": "S", "groups": [ { "name": "g", "parts": [ { "name": "p", "runs": [ { "label": "L" } ] } ] } ] }"#
            )
        } throws: { error in
            guard case let .unreadable(path, _) = error as? TestPartsFileError else {
                return false
            }
            return path == "Parts.json"
        }
    }

    @Test("a group is found by name; an unknown name lists the file's groups")
    func groupLookup() throws {
        // Given: the valid file.
        let parts = try decode(Self.validJSON)

        // When: one known and one unknown group are asked for.
        let devices = try parts.group(named: "devices")

        // Then: the known one comes back; the unknown one names both groups.
        #expect(devices.parts.map(\.name) == ["phone", "duo"])
        #expect(throws: TestPartsFileError.unknownGroup("nope", known: ["devices", "with-pixels"])) {
            try parts.group(named: "nope")
        }
    }

    @Test("the Duo's two displays in two parts of one group are refused: one simulator, one part")
    func oneSimulatorOnePart() {
        // Given: the cover and the inner display as two parts that would start together.
        let split = file([
            TestPart(name: "cover", runs: [TestPartRun(label: "UI", plan: "UI", device: "duo-cover")]),
            TestPart(name: "inner", runs: [TestPartRun(label: "UI", plan: "UI", device: "duo-inner")])
        ])

        // When/Then: one problem naming both parts and the simulator they share.
        #expect(split.problems == [
            "group 'group': parts 'cover', 'inner' share the SIM_DEVICE_TYPE_DUO simulator — "
                + "one simulator's runs go in one part, one after the other"
        ])
    }

    @Test("a part whose runs land on two simulators is refused")
    func onePartOneSimulator() {
        // Given: one part with an iPhone run and an iPad run.
        let mixed = file([
            TestPart(name: "mixed", runs: [
                TestPartRun(label: "UI", plan: "UI"),
                TestPartRun(label: "UI", plan: "UI", device: "ipad")
            ])
        ])

        // When/Then: the part is one device, so it is a problem.
        #expect(mixed.problems == [
            "group 'group', part 'mixed': its runs land on more than one simulator "
                + "(SIM_DEVICE_TYPE_IOS, SIM_DEVICE_TYPE_IPAD) — a part is one device"
        ])
    }

    @Test("a run names a plain label, a plan, a known device and mode, and compares references only on the iPhone")
    func runRules() {
        // Given: a label with a space, no plan, an unknown device, and a reference run on the iPad with an
        // unknown mode.
        let parts = file([
            TestPart(name: "odd", runs: [TestPartRun(label: "with space", plan: "", device: "watch")]),
            TestPart(
                name: "tablet",
                runs: [TestPartRun(label: "Pixels", plan: "Pixels", device: "ipad", recordSnapshots: "sometimes")]
            )
        ])

        // When: the rules run.
        let problems = parts.problems

        // Then: every broken rule is reported once.
        #expect(problems == [
            "group 'group', part 'odd', run 'with space': a label must be a non-empty word without spaces or '/'",
            "group 'group', part 'odd', run 'with space': names no plan",
            "group 'group', part 'odd', run 'with space': 'watch' is not a device (iphone, ipad, duo-cover, duo-inner)",
            "group 'group', part 'tablet', run 'Pixels-iPad': 'sometimes' is not a snapshot recording mode",
            "group 'group', part 'tablet', run 'Pixels-iPad': "
                + "a run that compares snapshot references stays on the canonical iPhone"
        ])
    }

    @Test("part names and run labels are unique within a group; a part has a run")
    func groupRules() {
        // Given: two parts named alike, the same run twice on one device, and a part with no run.
        let parts = file([
            TestPart(name: "phone", runs: [TestPartRun(label: "UI", plan: "UI"), TestPartRun(label: "UI", plan: "UI")]),
            TestPart(name: "phone", runs: [])
        ])

        // When/Then: each is reported.
        #expect(parts.problems == [
            "group 'group': the part name 'phone' is used twice",
            "group 'group': the label 'UI' is used twice",
            "group 'group', part 'phone': has no run"
        ])
    }

    @Test("a file that breaks a rule cannot run any group")
    func invalidFileRunsNothing() {
        // Given: a file with no scheme.
        let parts = file([TestPart(name: "phone", runs: [TestPartRun(label: "UI", plan: "UI")])], scheme: "")

        // When/Then: asking for its one group throws the problems instead.
        #expect(throws: TestPartsFileError.invalid(["the file names no scheme"])) {
            try parts.group(named: "group")
        }
    }

    @Test("a run's armador test line: platform, scheme, label, device, mode, forwarded options, then the whole plan")
    func arguments() {
        // Given: a Duo UI run and an iPhone reference run.
        let duo = TestPartRun(label: "UI", plan: "UI", device: "duo-inner")
        let pixels = TestPartRun(label: "Pixels", plan: "Pixels", recordSnapshots: "never")
        let forwarded = ["--without-building", "--test-products=/p/x.xctestproducts", "--xcodebuild=via-tuist"]

        // When: each composes its child's argv.
        let duoLine = duo.testArguments(scheme: "S", forwarded: forwarded)
        let pixelsLine = pixels.testArguments(scheme: "S", forwarded: forwarded)

        // Then: the device is typed as `--device` (armador suffixes the label), the mode is single-token,
        // and no selector narrows the plan.
        #expect(duo.isWholePlan && pixels.isWholePlan)
        #expect(duoLine == ["ios", "S", "--label", "UI", "--device", "duo-inner"] + forwarded + ["-testPlan", "UI"])
        #expect(pixelsLine == ["ios", "S", "--label", "Pixels", "--device", "iphone", "--record-snapshots=never"]
            + forwarded + ["-testPlan", "Pixels"])
    }

    @Test("a narrowed run decodes its selectors and forwards each as -only-testing after the plan")
    func narrowedRun() throws {
        // Given: a Duo run narrowed to one class, as the file spells it.
        let parts = try decode("""
        { "scheme": "S", "groups": [ { "name": "g", "parts": [ { "name": "duo", "runs": [
          { "label": "Fold", "plan": "UI", "device": "duo-cover", "erase": true, "onlyTesting": ["AppUITests/FoldTests"] }
        ] } ] } ] }
        """)
        let run = try #require(parts.groups.first?.runs.first)

        // When: it composes its child's argv.
        let line = run.testArguments(scheme: "S", forwarded: ["--without-building"])

        // Then: the selector follows the plan, the run is not a whole-plan run, and the file is valid.
        #expect(run.onlyTesting == ["AppUITests/FoldTests"] && !run.isWholePlan)
        #expect(line == [
            "ios",
            "S",
            "--label",
            "Fold",
            "--device",
            "duo-cover",
            "--without-building",
            "-testPlan",
            "UI",
            "-only-testing:AppUITests/FoldTests"
        ])
        #expect(parts.problems.isEmpty, "\(parts.problems)")
    }

    @Test("a selector is <Target>[/<Class>[/<method>]] without spaces")
    func selectorRule() {
        // Given: a run with an empty component, a space and four components.
        let parts = file([
            TestPart(name: "phone",
                     runs: [TestPartRun(label: "UI", plan: "UI", onlyTesting: ["A//B", "A B", "A/B/C/D", "A/B/c"])])
        ])

        // When/Then: the three malformed selectors are reported, the well-formed one is not.
        #expect(parts.problems == [
            "group 'group', part 'phone', run 'UI': 'A//B' is not a test selector (<Target>[/<Class>[/<method>]])",
            "group 'group', part 'phone', run 'UI': 'A B' is not a test selector (<Target>[/<Class>[/<method>]])",
            "group 'group', part 'phone', run 'UI': 'A/B/C/D' is not a test selector (<Target>[/<Class>[/<method>]])"
        ])
    }
}
