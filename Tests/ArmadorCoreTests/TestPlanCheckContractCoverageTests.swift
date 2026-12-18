//
//  TestPlanCheckContractCoverageTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The Contract coverage rule of `armador check-test-plans`: every test target whose sources use the
/// Contract plan's tag is listed in the Contract plan, since the Logic plan skips that tag everywhere.
@Suite("TestPlanCheck — every target that uses the contract tag is in the Contract plan")
struct TestPlanCheckContractCoverageTests {
    private typealias Fixtures = TestPlanFixtures

    private static let tag = TestPlanFixtures.tag
    /// A test that carries the tag.
    private static let liveSource = "@Test(.tags(\(tag))) func live() {}"

    /// The passing Contract plan, which lists `FeatureTests` alone.
    private func contract() throws -> TestPlanFile {
        try Fixtures.plan("Contract", entries: [Fixtures.entry("FeatureTests", selectedTags: [Self.tag])])
    }

    @Test("a target whose sources use the tag, missing from the Contract plan, is reported with the file")
    func missingTarget() throws {
        // Given: a target the Contract plan does not list, with the tag after code on a line that ends in a
        // comment.
        let sources = [
            "ApplicationTests": [
                "Projects/Application/Tests/Plain.swift": "@Test func plain() {}",
                "Projects/Application/Tests/LiveTests.swift": "@Test(.tags(\(Self.tag))) // talks to the service\nfunc live() {}"
            ]
        ]

        // When: the coverage rule reads the sources.
        let problems = try TestPlanCheck.contractCoverageProblems(contract: contract(), testSources: sources)

        // Then: one problem names the target and the file that uses the tag.
        #expect(problems.count == 1, "\(problems)")
        #expect(problems.first?.contains("ApplicationTests") == true, "\(problems)")
        #expect(problems.first?.contains("Projects/Application/Tests/LiveTests.swift") == true, "\(problems)")
    }

    @Test("a longer identifier and a comment-only line are not a use of the tag")
    func notAUse() throws {
        // Given: an unlisted target whose sources name the tag only inside a longer identifier and on lines
        // that are only a comment.
        let sources = [
            "ApplicationTests": [
                "Projects/Application/Tests/OtherTests.swift": """
                @Test(.tags(\(Self.tag)Mirror)) func mirror() {}
                // \(Self.tag) is selected by the Contract plan
                    /* \(Self.tag) */
                """
            ]
        ]

        // When: the coverage rule reads the sources.
        let problems = try TestPlanCheck.contractCoverageProblems(contract: contract(), testSources: sources)

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("a target the Contract plan lists may use the tag")
    func listedTarget() throws {
        // Given: the listed target uses the tag at the end of a line.
        let source = "extension Tag { static let x = Tag\(Self.tag)"
        let sources = ["FeatureTests": ["Projects/Feature/Tests/LiveTests.swift": source]]

        // When: the coverage rule reads the sources.
        let problems = try TestPlanCheck.contractCoverageProblems(contract: contract(), testSources: sources)

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("without a Contract plan the sources are not checked")
    func noContractPlan() {
        // Given: the passing repository without its Contract plan, and a target whose sources use the tag.
        var plans = Fixtures.passingPlans
        plans["Contract"] = nil
        let sources = ["ApplicationTests": ["Projects/Application/Tests/LiveTests.swift": Self.liveSource]]

        // When: the whole check runs.
        let problems = TestPlanCheck(plans: plans,
                                     modules: Fixtures.modules,
                                     partsFile: Fixtures.partsFile,
                                     manifests: [:],
                                     projectName: Fixtures.projectName,
                                     testSources: sources).problems

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("with the Contract plan the whole check reports an unlisted target that uses the tag")
    func wholeCheck() {
        // Given: the passing repository and an unlisted target whose sources use the tag.
        let sources = ["ApplicationTests": ["Projects/Application/Tests/LiveTests.swift": Self.liveSource]]

        // When: the whole check runs.
        let problems = TestPlanCheck(plans: Fixtures.passingPlans,
                                     modules: Fixtures.modules,
                                     partsFile: Fixtures.partsFile,
                                     manifests: [:],
                                     projectName: Fixtures.projectName,
                                     testSources: sources).problems

        // Then: that target is reported.
        #expect(problems.count == 1, "\(problems)")
        #expect(problems.first?.contains("ApplicationTests") == true, "\(problems)")
    }
}
