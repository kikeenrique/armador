//
//  TestPlanCheckContractTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The Contract rule of `armador check-test-plans`: the Contract plan selects one tag alone, and the
/// Logic plan skips it on every target.
@Suite("TestPlanCheck — the Contract plan and the Logic plan's skip")
struct TestPlanCheckContractTests {
    private typealias Fixtures = TestPlanFixtures

    private static let known: Set<String> = ["FeatureTests", "ApplicationTests"]
    private static let tag = TestPlanFixtures.tag

    private func logic(_ entries: [[String: Any]]? = nil) throws -> TestPlanFile {
        // swiftlint:disable:previous discouraged_optional_collection - nil (the passing entries) is not empty (no entry)
        try Fixtures.plan("Logic", entries: entries ?? [
            Fixtures.entry("FeatureTests", parallel: true, skippedTags: [Self.tag]),
            Fixtures.entry("ApplicationTests", parallel: true, skippedTags: [Self.tag])
        ])
    }

    private func problems(contract entries: [[String: Any]], logic: TestPlanFile? = nil) throws -> [String] {
        try TestPlanCheck.contractProblems(contract: Fixtures.plan("Contract", entries: entries),
                                           logic: logic ?? self.logic(),
                                           knownTargets: Self.known)
    }

    @Test("a Contract plan selecting one tag on every target, skipped by Logic everywhere, passes")
    func passes() throws {
        // Given/When: two Contract entries on the same tag and the passing Logic plan.
        let problems = try problems(contract: [
            Fixtures.entry("FeatureTests", selectedTags: [Self.tag]),
            Fixtures.entry("ApplicationTests", selectedTags: [Self.tag])
        ])

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("a Contract plan with no target is reported")
    func empty() throws {
        // Given/When: an empty Contract plan.
        // Then: only that is reported.
        #expect(try problems(contract: []) == ["the Contract plan must list at least one target"])
    }

    @Test("an entry without the filter, with two tags, with a skip, or on an unknown target is reported")
    func entryFailures() throws {
        // Given/When: one entry per failure, beside one good entry.
        let problems = try problems(contract: [
            Fixtures.entry("FeatureTests", selectedTags: [Self.tag]),
            Fixtures.entry("ApplicationTests"),
            Fixtures.entry("FeatureTests", selectedTags: [Self.tag, ".other"]),
            Fixtures.entry("FeatureTests", selectedTags: [Self.tag], skippedTags: [".slow"]),
            Fixtures.entry("GoneTests", selectedTags: [Self.tag])
        ])

        // Then: each is named.
        #expect(problems == [
            "ApplicationTests has no selectedTags in the Contract plan",
            "FeatureTests selects [\"\(Self.tag)\", \".other\"] rather than exactly one tag",
            "FeatureTests also carries skippedTags in the Contract plan",
            "the Contract plan lists GoneTests, which no Projects/<Module>/ folder produces"
        ])
    }

    @Test("entries selecting different tags are reported, and Logic is not checked against either")
    func differentTags() throws {
        // Given/When: two entries on different tags, and a Logic plan that skips nothing.
        let problems = try problems(contract: [
            Fixtures.entry("FeatureTests", selectedTags: [Self.tag]),
            Fixtures.entry("ApplicationTests", selectedTags: [".live"])
        ], logic: logic([Fixtures.entry("FeatureTests", parallel: true)]))

        // Then: only the disagreement is reported.
        #expect(problems == ["the Contract plan selects different tags on different targets: [\"\(Self.tag)\", \".live\"]"])
    }

    @Test("a Logic entry that does not skip the Contract tag, or that selects tags, is reported")
    func logicFailures() throws {
        // Given/When: a passing Contract plan and a Logic plan with one entry per failure.
        let problems = try problems(contract: [Fixtures.entry("FeatureTests", selectedTags: [Self.tag])],
                                    logic: logic([
                                        Fixtures.entry("FeatureTests", parallel: true),
                                        Fixtures.entry("ApplicationTests", parallel: true, skippedTags: [".slow"]),
                                        Fixtures.entry("ApplicationTests",
                                                       parallel: true,
                                                       selectedTags: [".fast"],
                                                       skippedTags: [Self.tag])
                                    ]))

        // Then: each is named.
        #expect(problems == [
            "FeatureTests has no skippedTags in the Logic plan",
            "ApplicationTests skips [\".slow\"], which does not include \(Self.tag)",
            "ApplicationTests carries selectedTags in the Logic plan — it would narrow the gate"
        ])
    }
}
