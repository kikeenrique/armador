//
//  TestPlanMembershipTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing

/// Every test target appears in exactly one lane's plan (ADR-0028; `specs/testing-strategy.md`
/// § The lanes are five test plans on ONE scheme). A plan lists targets, so a target nobody added to
/// one runs nowhere and stays green; this suite makes that red.
///
/// It lives in armador's package because `test-armador` runs before `tuist generate` in the CI push
/// lanes, so it needs no generated project. The expected targets are read off the folder convention
/// the Tuist helpers encode (`Projects/<Module>/Tests/` → `<Module>Tests`, …), because a new folder is
/// what a developer creates first. The repository is read through `#filePath`.
@Suite("Test plan membership")
struct TestPlanMembershipTests {
    // MARK: - The plan file's shape (Xcode's `.xctestplan`, version 1)

    /// One `.xctestplan` file. Only the fields this guard asserts on are decoded; anything else Xcode
    /// writes is ignored, so a plan gaining an unrelated option does not red the suite.
    private struct TestPlan: Decodable {
        var defaultOptions: DefaultOptions
        var testTargets: [Entry]
        var version: Int
    }

    /// ``DefaultOptions``' coding keys, a sibling for the same reason as ``EntryCodingKeys``.
    private enum DefaultOptionsCodingKeys: String, CodingKey {
        case codeCoverage
        case commandLineArgumentEntries
    }

    private struct DefaultOptions: Decodable {
        var codeCoverage: Bool?
        /// Decoded as empty when the key is absent, as ``Entry``'s identifier lists are.
        var commandLineArgumentEntries: [ArgumentEntry]

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: DefaultOptionsCodingKeys.self)
            codeCoverage = try container.decodeIfPresent(Bool.self, forKey: .codeCoverage)
            commandLineArgumentEntries = try container.decodeIfPresent([ArgumentEntry].self,
                                                                       forKey: .commandLineArgumentEntries) ?? []
        }
    }

    private struct ArgumentEntry: Decodable {
        var argument: String
    }

    /// ``Entry``'s coding keys, a sibling rather than a nested type: nesting them inside `Entry` would
    /// be two levels deep, which the `nesting` rule refuses.
    private enum EntryCodingKeys: String, CodingKey {
        case selectedTags
        case skippedTags
        case selectedTests
        case skippedTests
        case target
    }

    private struct Entry: Decodable {
        var selectedTags: TagFilter?
        var skippedTags: TagFilter?
        /// The two identifier lists, decoded as empty when the key is absent: absent and empty mean the
        /// same to this guard, and `discouraged_optional_collection` keeps optional collections out.
        var selectedTests: [String]
        var skippedTests: [String]
        var target: TargetReference

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: EntryCodingKeys.self)
            selectedTags = try container.decodeIfPresent(TagFilter.self, forKey: .selectedTags)
            skippedTags = try container.decodeIfPresent(TagFilter.self, forKey: .skippedTags)
            selectedTests = try container.decodeIfPresent([String].self, forKey: .selectedTests) ?? []
            skippedTests = try container.decodeIfPresent([String].self, forKey: .skippedTests) ?? []
            target = try container.decode(TargetReference.self, forKey: .target)
        }
    }

    /// One row of the folder convention: the test directory a module may hold, the lane its target
    /// belongs to, and the suffix the target's name carries.
    private struct Convention {
        var folder: String
        var lane: String
        var suffix: String
    }

    private struct TagFilter: Decodable {
        var tags: [String]
    }

    private struct TargetReference: Decodable {
        var containerPath: String
        var identifier: String
        var name: String
    }

    // MARK: - Locating the repository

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

    /// The four structural lanes, the tag-selected one, and the showcase plan, by plan file name.
    /// Internal, not private: `@Test(arguments:)` evaluates its collection outside the type's own
    /// access context, so a private one does not compile.
    static let structuralPlanNames = ["Logic", "Snapshot", "Accessibility", "UITests"]
    static let contractPlanName = "Contract"
    /// Gates nothing: `armador showcase` runs it (`specs/testing-strategy.md` § UI-test lane).
    static let showcasePlanName = "Showcase"
    static var allPlanNames: [String] {
        structuralPlanNames + [contractPlanName, showcasePlanName]
    }

    /// The launch argument only the Showcase plan passes; `ShowcaseUITests` skips without it.
    private static let showcaseSwitch = "-showcaseCaptures YES"

    /// Every entry's container. The plans live at the repository root so this one spelling is right for
    /// both readers: Tuist resolves it relative to the manifest and silently drops a plan it cannot
    /// resolve (a green, empty lane), Xcode's editor relative to the plan file's own folder.
    private static let expectedContainerPath = "container:ExampleApp.xcodeproj"

    private static func loadPlan(named name: String) throws -> TestPlan {
        let url = repositoryRoot
            .appendingPathComponent("\(name).xctestplan")
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(TestPlan.self, from: data)
    }

    /// Target names listed by a plan, in file order.
    private static func targetNames(in plan: TestPlan) -> [String] {
        plan.testTargets.map(\.target.name)
    }

    // MARK: - The expected lists, derived from the folder convention

    /// `<lane name>: <the test targets that lane must list>`, read off `Projects/`.
    ///
    /// A module directory is one that holds a `Sources/` folder — which is what keeps `Projects/tools`
    /// (armador's own SwiftPM package, outside the Tuist graph) out of the derivation.
    private static func expectedTargetsByLane() throws -> [String: Set<String>] {
        let projects = repositoryRoot.appendingPathComponent("Projects")
        let entries = try FileManager.default.contentsOfDirectory(at: projects,
                                                                  includingPropertiesForKeys: [.isDirectoryKey])
        var expected: [String: Set<String>] = ["Logic": [], "Snapshot": [], "Accessibility": [], "UITests": []]
        // The whole convention, in one table.
        let convention = [
            Convention(folder: "Tests", lane: "Logic", suffix: "Tests"),
            Convention(folder: "SnapshotTests", lane: "Snapshot", suffix: "SnapshotTests"),
            Convention(folder: "AccessibilityTests", lane: "Accessibility", suffix: "AccessibilityTests"),
            Convention(folder: "UITests", lane: "UITests", suffix: "UITests")
        ]
        for entry in entries {
            let module = entry.lastPathComponent
            guard directoryExists(entry.appendingPathComponent("Sources")) else {
                continue
            }
            for rule in convention where directoryExists(entry.appendingPathComponent(rule.folder)) {
                expected[rule.lane, default: []].insert("\(module)\(rule.suffix)")
            }
        }
        #expect(!(expected["Logic"] ?? []).isEmpty,
                "the #filePath climb must reach Projects/ and find module directories there")
        return expected
    }

    private static func directoryExists(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    }

    // MARK: - The tag, read from its single Swift definition

    /// The tag symbol declared in `TestsCoreKit/Sources/Support/Tag+IntegrationContract.swift`, with
    /// the leading dot the plan files spell it with.
    ///
    /// Read rather than hard-coded so a rename in the Swift file reds the plans that still carry the
    /// old string.
    private static func tagInSource() throws -> String {
        let url = repositoryRoot
            .appendingPathComponent("Projects/TestsCoreKit/Sources/Support/Tag+IntegrationContract.swift")
        let text = try String(contentsOf: url, encoding: .utf8)
        let pattern = try NSRegularExpression(pattern: #"static var (\w+): Self"#)
        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        let matches = pattern.matches(in: text, range: range)
        try #require(matches.count == 1,
                     "exactly one tag must be declared in Tag+IntegrationContract.swift, found \(matches.count)")
        let symbolRange = try #require(Range(matches[0].range(at: 1), in: text))
        return ".\(text[symbolRange])"
    }

    // MARK: - Tests

    @Test("every test target the folder convention implies is in exactly one structural plan")
    func structuralPlansPartitionTheTestTargets() throws {
        // Given: the targets `Projects/<Module>/{Tests,SnapshotTests,AccessibilityTests,UITests}/`
        // implies, and the four structural plans as they stand on disk.
        let expected = try Self.expectedTargetsByLane()

        for lane in Self.structuralPlanNames {
            let plan = try Self.loadPlan(named: lane)
            let listed = Self.targetNames(in: plan)

            // When: the plan's list is compared with the lane's expected set, both ways.
            let listedSet = Set(listed)
            #expect(listedSet.count == listed.count,
                    "\(lane).xctestplan lists a target twice: \(listed.sorted())")

            // Then: nothing is missing (a new test folder with no plan entry would run NOWHERE) and
            // nothing is surplus (a plan entry for a target that no longer exists).
            let missing = (expected[lane] ?? []).subtracting(listedSet).sorted()
            let surplus = listedSet.subtracting(expected[lane] ?? []).sorted()
            #expect(missing.isEmpty,
                    "\(lane).xctestplan is missing \(missing) — those targets run in NO lane")
            #expect(surplus.isEmpty,
                    "\(lane).xctestplan lists \(surplus), which no Projects/<Module>/ folder produces")
        }

        // And: the four lanes are disjoint, so no target is gated twice.
        var seen: [String: String] = [:]
        for lane in Self.structuralPlanNames {
            for name in try Self.targetNames(in: Self.loadPlan(named: lane)) {
                #expect(seen[name] == nil,
                        "\(name) is in both \(seen[name] ?? "") and \(lane) — a target belongs to one lane")
                seen[name] = lane
            }
        }
    }

    @Test("the Contract plan selects the tag and nothing else")
    func contractPlanIsTagOnly() throws {
        // Given: the Contract plan, and the tag as its Swift definition spells it.
        let plan = try Self.loadPlan(named: Self.contractPlanName)
        let tag = try Self.tagInSource()
        try #require(!plan.testTargets.isEmpty, "the Contract plan must list at least one target")

        // When/Then: EVERY entry carries the include filter — an entry without one would drag that
        // whole target's untagged tests into the live run. The rule the Contract plan filters by tag
        // alone, never by a hand-narrowed target list, is `specs/testing-strategy.md` § The lanes are
        // five test plans on ONE scheme.
        for entry in plan.testTargets {
            let selected = try #require(entry.selectedTags,
                                        "\(entry.target.name) has no selectedTags in the Contract plan")
            #expect(selected.tags == [tag],
                    "\(entry.target.name) selects \(selected.tags) rather than exactly [\(tag)]")
            #expect(entry.skippedTags == nil,
                    "\(entry.target.name) also carries skippedTags in the Contract plan")
        }

        // And: it lists only targets that exist.
        let allExpected = try Self.expectedTargetsByLane().values.reduce(into: Set<String>()) { $0.formUnion($1) }
        for name in Self.targetNames(in: plan) {
            #expect(allExpected.contains(name),
                    "the Contract plan lists \(name), which no Projects/<Module>/ folder produces")
        }
    }

    @Test("the Logic plan skips the tag on every target, so the push gate is offline")
    func logicPlanSkipsTheTag() throws {
        // Given: the Logic plan and the same tag.
        let plan = try Self.loadPlan(named: "Logic")
        let tag = try Self.tagInSource()

        // When/Then: every entry skips it. One entry without the skip is enough to put a live-network
        // suite back on the push gate, where a third-party outage would red an unrelated PR.
        for entry in plan.testTargets {
            let skipped = try #require(entry.skippedTags,
                                       "\(entry.target.name) has no skippedTags in the Logic plan")
            #expect(skipped.tags.contains(tag),
                    "\(entry.target.name) skips \(skipped.tags), which does not include \(tag)")
            #expect(entry.selectedTags == nil,
                    "\(entry.target.name) carries selectedTags in the Logic plan — it would narrow the gate")
        }
    }

    @Test("only the Showcase plan passes the capture switch, and it lists only the app's UI-test target")
    func showcasePlanCarriesTheSwitch() throws {
        // Given: the Showcase plan, every other plan, and the flow that reads the switch.
        let showcase = try Self.loadPlan(named: Self.showcasePlanName)
        let flow = try String(contentsOf: Self.repositoryRoot
            .appendingPathComponent("Projects/Application/UITests/UserFlows/ShowcaseUITests.swift"),
            encoding: .utf8)

        // When/Then: the Showcase plan lists ApplicationUITests alone and passes the switch — the flow
        // runs nowhere else, and a renamed switch reds here rather than skipping the flow silently.
        #expect(Self.targetNames(in: showcase) == ["ApplicationUITests"],
                "the Showcase plan lists \(Self.targetNames(in: showcase)), not just ApplicationUITests")
        let arguments = showcase.defaultOptions.commandLineArgumentEntries.map(\.argument)
        #expect(arguments == [Self.showcaseSwitch],
                "the Showcase plan passes \(arguments), not [\(Self.showcaseSwitch)]")
        let key = String(Self.showcaseSwitch.dropFirst().prefix { $0 != " " })
        #expect(flow.contains("\"\(key)\""), "ShowcaseUITests no longer reads the \(key) switch the plan passes")

        // And: no lane passes it, so the UITests lane skips the flow instead of photographing.
        for lane in Self.structuralPlanNames + [Self.contractPlanName] {
            let entries = try Self.loadPlan(named: lane).defaultOptions.commandLineArgumentEntries
            #expect(!entries.map(\.argument).contains(Self.showcaseSwitch),
                    "\(lane).xctestplan passes the showcase switch — the lane would photograph")
        }
    }

    @Test("no plan holds a test back BY NAME", arguments: TestPlanMembershipTests.allPlanNames)
    func noPlanCarriesAnIdentifierList(planName: String) throws {
        // Given: one plan. `selectedTests` / `skippedTests` hold tests back by name, which rots silently:
        // a renamed test quietly stops being held back, or stops running (ADR-0028).
        let plan = try Self.loadPlan(named: planName)

        // When/Then: neither key is present with content anywhere.
        for entry in plan.testTargets {
            #expect(entry.selectedTests.isEmpty,
                    "\(planName).xctestplan selects tests by name in \(entry.target.name)")
            #expect(entry.skippedTests.isEmpty,
                    "\(planName).xctestplan skips tests by name in \(entry.target.name)")
        }
    }

    @Test("every plan enables coverage and spells its container relative to the manifest",
          arguments: TestPlanMembershipTests.allPlanNames)
    func planOptionsAndContainers(planName: String) throws {
        // Given: one plan. Coverage lives in `defaultOptions` because `TestAction.testPlans(…)` takes
        // no `options:` — a plan owns them — so a plan that forgets it silently stops reporting.
        let plan = try Self.loadPlan(named: planName)

        // When/Then: coverage is on, the version is the one Xcode writes, and every container resolves.
        #expect(plan.defaultOptions.codeCoverage == true,
                "\(planName).xctestplan does not enable codeCoverage")
        #expect(plan.version == 1, "\(planName).xctestplan is version \(plan.version), not 1")
        for entry in plan.testTargets {
            #expect(entry.target.containerPath == Self.expectedContainerPath,
                    """
                    \(planName).xctestplan spells \(entry.target.name)'s container as \
                    '\(entry.target.containerPath)' — Tuist drops a plan whose container it cannot \
                    resolve, and the lane then runs nothing
                    """)
            #expect(!entry.target.identifier.isEmpty,
                    "\(planName).xctestplan gives \(entry.target.name) an empty identifier")
        }
    }
}
