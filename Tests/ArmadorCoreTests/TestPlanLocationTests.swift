//
//  TestPlanLocationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// Where each test plan sits, from the generated schemes, and the container check that follows it.
@Suite("TestPlanLocation — plans found through the scheme files")
struct TestPlanLocationTests {
    private typealias Fixtures = TestPlanFixtures

    /// Facts whose manifests sit in `tuistDirectory`, with `workspaceSchemes` and `projects`.
    private func facts(tuistDirectory: String,
                       workspaceSchemes: [GatheredScheme] = [],
                       projects: [GatheredProject]) -> GatheredFacts {
        GatheredFacts(armadorVersion: "1.0.0",
                      stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                      tuistDirectory: tuistDirectory,
                      workspaceName: "Example",
                      workspaceSchemes: workspaceSchemes,
                      projects: projects,
                      organizationName: nil,
                      fileHeaderTemplate: nil,
                      fileHeaderTemplateFile: nil,
                      compatibleXcodeVersions: nil,
                      defaultScheme: "Example",
                      tasks: [],
                      taskFiles: [])
    }

    /// A scheme whose file references `plans` (`container:` removed), in a container in `directory`.
    private func scheme(plans: [String], directory: String) -> GatheredScheme {
        GatheredScheme(name: "Example", file: XcodeSchemeFile(testPlans: plans), containerDirectory: directory)
    }

    /// The project `Example` in `path`, with one test target.
    private func project(path: String, schemes: [GatheredScheme] = []) -> GatheredProject {
        GatheredProject(name: "Example",
                        path: path,
                        targets: [GatheredTarget(name: "FeatureTests", product: "unit_tests_bundle")],
                        schemes: schemes)
    }

    /// The Logic plan listing `FeatureTests` in `container`.
    private func logic(container: String) throws -> TestPlanFile {
        try Fixtures.plan("Logic", entries: [Fixtures.entry("FeatureTests", parallel: true, container: container)])
    }

    @Test("a plan beside Workspace.swift is placed by the workspace scheme, its container read from there")
    func besideWorkspace() throws {
        // Given: a workspace scheme in Apps/ naming Logic.xctestplan; the project in Apps/Example.
        let facts = facts(tuistDirectory: "Apps",
                          workspaceSchemes: [scheme(plans: ["Logic.xctestplan"], directory: "Apps")],
                          projects: [project(path: "Apps/Example")])

        // When: the plans are located and the container checked.
        let located = TestPlanLocation.paths(facts: facts)
        let problems = try TestPlanCheck.optionsAndContainerProblems(logic(container: "container:Example/Example.xcodeproj"),
                                                                     planPath: located["Logic"] ?? "",
                                                                     containers: TestPlanLocation.containers(facts: facts))

        // Then: the plan sits beside Workspace.swift and its container is the gathered project.
        #expect(located == ["Logic": "Apps/Logic.xctestplan"])
        #expect(problems.isEmpty)
    }

    @Test("a plan beside a Project.swift one level down is placed by that project's scheme")
    func besideProject() throws {
        // Given: a project scheme in Apps/Example naming Logic.xctestplan, no workspace scheme naming it.
        let facts = facts(tuistDirectory: "Apps",
                          workspaceSchemes: [scheme(plans: [], directory: "Apps")],
                          projects: [project(path: "Apps/Example",
                                             schemes: [scheme(plans: ["Logic.xctestplan"], directory: "Apps/Example")])])

        // When: the plans are located and the container checked.
        let located = TestPlanLocation.paths(facts: facts)
        let problems = try TestPlanCheck.optionsAndContainerProblems(logic(container: "container:Example.xcodeproj"),
                                                                     planPath: located["Logic"] ?? "",
                                                                     containers: TestPlanLocation.containers(facts: facts))

        // Then: the plan sits beside that Project.swift, its container the project beside it.
        #expect(located == ["Logic": "Apps/Example/Logic.xctestplan"])
        #expect(problems.isEmpty)
    }

    @Test("a plan at the root, with everything there, keeps the container spelling it always had")
    func atRoot() throws {
        // Given: everything at the root, the workspace scheme naming Logic.xctestplan.
        let facts = facts(tuistDirectory: "",
                          workspaceSchemes: [scheme(plans: ["Logic.xctestplan"], directory: "")],
                          projects: [project(path: "")])

        // When: the plans are located and the container checked.
        let located = TestPlanLocation.paths(facts: facts)
        let problems = try TestPlanCheck.optionsAndContainerProblems(logic(container: "container:Example.xcodeproj"),
                                                                     planPath: located["Logic"] ?? "",
                                                                     containers: TestPlanLocation.containers(facts: facts))

        // Then: the plan at the root, its container the root project.
        #expect(located == ["Logic": "Logic.xctestplan"])
        #expect(problems.isEmpty)
    }

    @Test("facts whose schemes name no plan fall back to the plan in the Tuist folder")
    func noSchemePlan() {
        // Given: facts gathered from schemes that record no test plan, the manifests in Apps/.
        let facts = facts(tuistDirectory: "Apps", projects: [project(path: "Apps/Example")])
        let paths = TuistManifestPaths(facts: facts, tuistFolder: "Tuist")

        // When: the Logic plan is placed.
        let path = TestPlanLocation.path(of: "Logic", located: TestPlanLocation.paths(facts: facts), paths: paths)

        // Then: today's lookup, in the Tuist folder.
        #expect(path == "Apps/Logic.xctestplan")
    }

    @Test("a container naming no gathered project, or a target its project lacks, is reported")
    func inconsistentContainer() throws {
        // Given: the project in Apps/Example, and plans beside Workspace.swift pointing elsewhere.
        let containers = TestPlanLocation.containers(facts: facts(tuistDirectory: "Apps",
                                                                  projects: [project(path: "Apps/Example")]))
        let wrongProject = try logic(container: "container:Example.xcodeproj")
        let wrongTarget = try Fixtures.plan("Logic", entries: [
            Fixtures.entry("OtherTests", parallel: true, container: "container:Example/Example.xcodeproj")
        ])

        // When: the containers are checked from Apps/Logic.xctestplan.
        let projectProblems = TestPlanCheck.optionsAndContainerProblems(wrongProject,
                                                                        planPath: "Apps/Logic.xctestplan",
                                                                        containers: containers)
        let targetProblems = TestPlanCheck.optionsAndContainerProblems(wrongTarget,
                                                                       planPath: "Apps/Logic.xctestplan",
                                                                       containers: containers)

        // Then: one line each, naming what the plan points at.
        #expect(projectProblems == [
            "Logic.xctestplan spells FeatureTests's container as 'container:Example.xcodeproj', which from "
                + "Apps/Logic.xctestplan names no generated project (Apps/Example/Example.xcodeproj) — Tuist drops a "
                + "plan whose container it cannot resolve, and the lane then runs nothing"
        ])
        #expect(targetProblems == [
            "Logic.xctestplan names OtherTests in Apps/Example/Example.xcodeproj, which has no such target"
        ])
    }
}
