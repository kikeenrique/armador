//
//  GeneratePlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("What one generate run does: phases, order, profile, facts and refusals")
struct GeneratePlanTests {
    /// A typed set of phases, with the phases that run and whether the facts follow.
    struct Selection: Sendable {
        let typed: Set<GeneratePhase>
        let phases: [GeneratePhase]
        let facts: Bool
    }

    private static let selections = [
        Selection(typed: [], phases: [.install, .generate], facts: true),
        Selection(typed: [.install], phases: [.install], facts: false),
        Selection(typed: [.warm], phases: [.warm], facts: false),
        Selection(typed: [.generate], phases: [.generate], facts: true),
        Selection(typed: [.warm, .install], phases: [.install, .warm], facts: false),
        Selection(typed: [.generate, .install], phases: [.install, .generate], facts: true),
        Selection(typed: [.generate, .warm], phases: [.warm, .generate], facts: true),
        Selection(typed: [.generate, .warm, .install], phases: [.install, .warm, .generate], facts: true)
    ]

    @Test("a plain run checks the links, then launches install and generate as ever, and gathers the facts")
    func plainRun() throws {
        // Given: a run with no flag.
        let plan = try GeneratePlan()

        // When: its steps are listed for an app with packages and for one without.
        let packages = plan.steps(tuistDirectory: "/repo/Apps", declaresPackages: true)
        let none = plan.steps(tuistDirectory: "/repo/Apps", declaresPackages: false)

        // Then: no warm, no profile and no demand for the pinned Xcode; without packages the install is
        // left out in silence.
        #expect(packages == [
            .checkLinks, .checkTuistVersion, .resolveTeam,
            .tuist(["install", "--path", "/repo/Apps"]),
            .tuist(["generate", "--no-open", "--path", "/repo/Apps"]),
            .gatherFacts
        ])
        #expect(none == [
            .checkLinks, .checkTuistVersion, .resolveTeam,
            .tuist(["generate", "--no-open", "--path", "/repo/Apps"]),
            .gatherFacts
        ])
        #expect(plan.closingLine == nil)
    }

    @Test("gather-only checks no link and launches neither install nor generate; it takes an output")
    func gatherOnly() throws {
        // Given: a run that only gathers, into a file of its own.
        let plan = try GeneratePlan(gatherOnly: true, hasOutput: true)

        // When / Then: the Tuist version, the team and the facts, nothing else.
        #expect(plan.steps(tuistDirectory: "/repo", declaresPackages: true)
            == [.checkTuistVersion, .resolveTeam, .gatherFacts])
        #expect(plan.closingLine == nil)
    }

    @Test("the typed phases alone run, in install, warm, generate order; the facts follow a generate only",
          arguments: selections)
    func phases(selection: Selection) throws {
        // Given / When: a run with those phase flags.
        let plan = try GeneratePlan(selected: selection.typed)
        let steps = plan.steps(tuistDirectory: "/repo", declaresPackages: true)

        // Then: those phases in the fixed order, the links checked first, the pinned Xcode asked for only
        // by a warm, and the facts last or not at all.
        #expect(plan.phases == selection.phases)
        #expect(steps.first == .checkLinks)
        #expect(steps.contains(.requirePinnedXcode) == selection.phases.contains(.warm))
        #expect((steps.last == .gatherFacts) == selection.facts)
        #expect(steps.contains(.gatherFacts) == selection.facts)
    }

    @Test("the full repair runs every step in order, the generate with the warm's default profile")
    func fullRepair() throws {
        // Given: the three phase flags and no profile.
        let plan = try GeneratePlan(selected: [.install, .warm, .generate])

        // When / Then: the pinned Xcode is required before any tuist starts, and the pair of warm and
        // generate names one profile.
        #expect(plan.steps(tuistDirectory: "/repo", declaresPackages: true) == [
            .checkLinks, .requirePinnedXcode, .checkTuistVersion, .resolveTeam,
            .tuist(["install", "--path", "/repo"]),
            .tuist(["cache", "warm", "--cache-profile", "only-external", "--path", "/repo"]),
            .tuist(["generate", "--no-open", "--cache-profile", "only-external", "--path", "/repo"]),
            .gatherFacts
        ])
    }

    @Test("a typed profile reaches the warm and the generate as typed, never the install",
          arguments: ["all-possible", "none", "an app's own"])
    func typedProfile(profile: String) throws {
        // Given: every phase, with a profile Tuist ships or one of an app's own.
        let plan = try GeneratePlan(selected: [.install, .warm, .generate], profile: profile)

        // When / Then: the name is passed on unjudged.
        let steps = plan.steps(tuistDirectory: "/repo", declaresPackages: true)
        #expect(steps.contains(.tuist(["install", "--path", "/repo"])))
        #expect(steps.contains(.tuist(["cache", "warm", "--cache-profile", profile, "--path", "/repo"])))
        #expect(steps.contains(.tuist(["generate", "--no-open", "--cache-profile", profile, "--path", "/repo"])))
    }

    @Test("a generate without a warm names a profile only when one was typed")
    func generateProfile() throws {
        // Given / When / Then: none typed, one typed with the flag, and one typed on a plain run.
        #expect(try GeneratePlan(selected: [.generate]).generateProfile == nil)
        #expect(try GeneratePlan(selected: [.generate], profile: "all-possible").generateProfile == "all-possible")
        #expect(try GeneratePlan(profile: "none").generateProfile == "none")
    }

    @Test("an install asked for by name says when there is nothing to install")
    func nothingToInstall() throws {
        // Given: `--install` in an app that declares no package.
        let plan = try GeneratePlan(selected: [.install])

        // When / Then: a line in place of the launch, and no failure.
        #expect(plan.steps(tuistDirectory: "/repo", declaresPackages: false)
            == [.checkLinks, .checkTuistVersion, .resolveTeam, .reportNothingToInstall])
        #expect(GeneratePlan.nothingToInstallLine.contains("nothing to install"))
    }

    @Test("a warm with no generate ends saying a generate is needed, with the warm's profile")
    func warmClosingLine() throws {
        // Given: a warm alone, one after an install with a profile, and one followed by a generate.
        let alone = try GeneratePlan(selected: [.warm]).closingLine
        let profiled = try GeneratePlan(selected: [.install, .warm], profile: "all-possible").closingLine
        let followed = try GeneratePlan(selected: [.warm, .generate]).closingLine

        // When / Then: the first two name the command that links what they stored; the third needs none.
        #expect(alone?.contains("mise run generate --generate --cache-profile only-external") == true)
        #expect(alone?.contains("before any test run") == true)
        #expect(profiled?.contains("--cache-profile all-possible") == true)
        #expect(followed == nil)
    }

    @Test("gather-only refuses each phase flag and a profile")
    func gatherOnlyRefusals() {
        // Given / When / Then: every combination stops as a usage error.
        for phase in GeneratePhase.allCases {
            #expect(throws: GeneratePlanError.gatherOnlyWithPhase) {
                try GeneratePlan(selected: [phase], gatherOnly: true)
            }
        }
        #expect(throws: GeneratePlanError.gatherOnlyWithPhase) {
            try GeneratePlan(profile: "none", gatherOnly: true)
        }
    }

    @Test("a profile nothing reads and an output nothing writes are refused, naming the flag to add")
    func uselessOptionRefusals() {
        // Given / When / Then: a profile for an install alone; an output with no generate.
        #expect(throws: GeneratePlanError.profileWithoutUse) {
            try GeneratePlan(selected: [.install], profile: "none")
        }
        for selected in [[.install], [.warm], [.install, .warm]] as [Set<GeneratePhase>] {
            #expect(throws: GeneratePlanError.outputWithoutFacts) {
                try GeneratePlan(selected: selected, hasOutput: true)
            }
        }
        #expect(GeneratePlanError.profileWithoutUse.description.contains("--warm or --generate"))
        #expect(GeneratePlanError.outputWithoutFacts.description.contains("--generate"))
        #expect(GeneratePlanError.gatherOnlyWithPhase.description.contains("--gather-only"))
    }

    @Test("a Swift package takes the plain run and gather-only, and stops on a phase flag or a profile")
    func swiftPackage() throws {
        // Given / When: the runs a package serves and those that ask for Tuist by name.
        let served = try [GeneratePlan(), GeneratePlan(hasOutput: true), GeneratePlan(gatherOnly: true)]
        let refused = try GeneratePhase.allCases.map { try GeneratePlan(selected: [$0]) } + [GeneratePlan(profile: "none")]

        // Then: the first go on; the others stop with one line that says why.
        #expect(served.allSatisfy { $0.packageStopLine == nil })
        for plan in refused {
            let line = try #require(plan.packageStopLine)
            #expect(line.hasPrefix("✗ generate: "))
            #expect(line.contains("Swift package") && !line.contains("\n"))
        }
    }
}
