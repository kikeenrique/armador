//
//  ModulesDirectoryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// Every path armador builds or matches under the modules folder follows a gathered modules folder other
/// than `Projects`, including a folder of several components.
@Suite("Modules folder other than Projects")
struct ModulesDirectoryTests {
    private static let modules = "Sources/Modules"

    @Test("the test matrix places a test source under a nested modules folder, and nothing under Projects")
    func matrixPlace() {
        // Given/When: a test source under the nested folder, and one under the default folder.
        let place = TestMatrix.place(of: "Sources/Modules/Feature/SnapshotTests/A.swift", modulesDirectory: Self.modules)
        let stray = TestMatrix.place(of: "Projects/Feature/SnapshotTests/A.swift", modulesDirectory: Self.modules)

        // Then: the module and kind follow the folder; the other path is not a test source.
        #expect(place?.kind == .snapshot)
        #expect(place?.module == "Feature")
        #expect(stray == nil)
    }

    @Test("the reference corpus files images under a nested modules folder by module and slot")
    func referenceImageCorpus() {
        // Given: a snapshot and an accessibility reference under the nested folder, and one under Projects.
        let paths = [
            "Sources/Modules/Feature/SnapshotTests/__Snapshots__/ASnapshotTests/card-macos.png",
            "Sources/Modules/Feature/AccessibilityTests/__Snapshots__/AAccessibilityTests/card.png",
            "Projects/Feature/SnapshotTests/__Snapshots__/ASnapshotTests/card.png"
        ]

        // When: the corpus is counted.
        let corpus = ReferenceImageCorpus(paths: paths, modulesDirectory: Self.modules)

        // Then: only the two references under the folder count.
        #expect(corpus.counts == ["Feature": [.macOS: 1, .accessibility: 1]])
    }

    @Test("code-style-fix's default paths start with the configured modules folder")
    func codeStyleDefaultPaths() {
        // Given/When: the defaults for a nested folder.
        let paths = CodeStyleFixInvocation.defaultPaths(modulesDirectory: Self.modules)

        // Then: the folder replaces Projects; the rest is unchanged.
        #expect(paths == ["Sources/Modules", "Tuist", "Project.swift", "Tuist.swift", "scripts", "tools"])
    }

    @Test("the header's module name reads the component after a nested modules folder")
    func headerModuleName() {
        // Given/When/Then: a module file, the tool package and a path outside the folder.
        #expect(CodeStyleHeaderFormatter.moduleName(relativePath: "Sources/Modules/Feature/Sources/A.swift",
                                                    appName: "ExampleApp",
                                                    modulesDirectory: Self.modules) == "Feature")
        #expect(CodeStyleHeaderFormatter.moduleName(relativePath: "Sources/Modules/tools/Armador/A.swift",
                                                    appName: "ExampleApp",
                                                    modulesDirectory: Self.modules) == "Tools")
        #expect(CodeStyleHeaderFormatter.moduleName(relativePath: "Sources/App/A.swift",
                                                    appName: "ExampleApp",
                                                    modulesDirectory: Self.modules) == "ExampleApp")
    }

    @Test("the line split classifies by the kind folder after a nested modules folder")
    func swiftFileCategory() {
        // Given/When/Then: production, tests and tooling under the nested folder; Projects is now tooling.
        #expect(SwiftFileCategory.classify(path: "Sources/Modules/Feature/Sources/A.swift",
                                           modulesDirectory: Self.modules) == .production)
        #expect(SwiftFileCategory.classify(path: "Sources/Modules/Feature/Tests/A.swift",
                                           modulesDirectory: Self.modules) == .tests)
        #expect(SwiftFileCategory.classify(path: "Sources/Modules/tools/Armador/Sources/A.swift",
                                           modulesDirectory: Self.modules) == .tooling)
        #expect(SwiftFileCategory.classify(path: "Projects/Feature/Sources/A.swift",
                                           modulesDirectory: Self.modules) == .tooling)
    }

    @Test("snapshot-record's directories sit in the configured modules folder")
    func snapshotRecordPlan() {
        // Given/When: a plan for a module in a nested folder.
        let plan = SnapshotRecordPlan(module: "Feature", modulesDirectory: Self.modules)

        // Then: the target is unchanged and the directories follow the folder.
        #expect(plan.target == "FeatureSnapshotTests")
        #expect(plan.testsDirectory == "Sources/Modules/Feature/SnapshotTests")
        #expect(plan.snapshotsDirectory == "Sources/Modules/Feature/SnapshotTests/__Snapshots__")
    }

    @Test("the modules graph lands in the Application catalog inside the configured modules folder")
    func modulesGraphOutputDirectory() {
        // Given/When/Then: the resources directory follows the folder.
        #expect(ModulesGraphInvocation.outputDirectory(modulesDirectory: Self.modules)
            == "Sources/Modules/Application/Sources/Application.docc/Resources")
    }

    @Test("diagrams names the configured modules folder when a module has no source")
    func diagramsMessage() {
        // Given/When/Then: a filtered run names the folder; an unfiltered one does not mention it.
        #expect(DiagramSources.noSourcesMessage(filter: "Feature", modulesDirectory: Self.modules)
            == "No .mmd files found in Sources/Modules/Feature/Sources/")
        #expect(DiagramSources.noSourcesMessage(filter: nil, modulesDirectory: Self.modules)
            == "No .mmd files found in any module.")
    }

    @Test("check-test-plans names the configured modules folder in its problems")
    func planCheckMessages() throws {
        // Given: no module, a Logic plan with an unknown target, and a Contract plan with one.
        let check = TestPlanCheck(plans: [:],
                                  modules: [:],
                                  partsFile: nil,
                                  manifests: [:],
                                  projectName: TestPlanFixtures.projectName,
                                  modulesDirectory: Self.modules)
        let logic = try TestPlanFixtures.plan("Logic", entries: [TestPlanFixtures.entry("GhostTests", parallel: true)])
        let contract = try TestPlanFixtures.plan("Contract", entries: [
            TestPlanFixtures.entry("GhostTests", selectedTags: [TestPlanFixtures.tag])
        ])

        // When: the rules run.
        let empty = check.problems
        let membership = TestPlanCheck.membershipProblems(plans: ["Logic": logic], expected: [:], modulesDirectory: Self.modules)
        let contractProblems = TestPlanCheck.contractProblems(contract: contract,
                                                              logic: nil,
                                                              knownTargets: [],
                                                              modulesDirectory: Self.modules)

        // Then: each problem names the nested folder.
        #expect(empty.contains { $0.hasPrefix("Sources/Modules/ holds no module with a Sources/ folder") })
        #expect(membership.contains { $0.hasSuffix("which no Sources/Modules/<Module>/ folder produces") })
        #expect(contractProblems
            .contains("the Contract plan lists GhostTests, which no Sources/Modules/<Module>/ folder produces"))
    }

    @Test("docs --check keeps the module's diagnostics under the configured modules folder, repo-relative")
    func docsCheckDiagnostics() {
        // Given: the module's warning under the nested folder and a dependency's warning.
        let log = """
        /repo/Sources/Modules/Feature/Sources/A.swift:3:1: warning: bad link
        /repo/Sources/Modules/Other/Sources/B.swift:1:1: warning: theirs
        """

        // When: the module's diagnostics are read.
        let lines = DocsCheckLog.moduleDiagnostics(in: log, module: "Feature", modulesDirectory: Self.modules)

        // Then: only the module's line, from the folder on.
        #expect(lines == ["Sources/Modules/Feature/Sources/A.swift:3:1: warning: bad link"])
    }

    @Test("the DocC catalogs are found under a nested modules folder")
    func docsCatalogs() throws {
        // Given: a catalog under the nested folder and one under Projects.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("modules-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        for directory in ["Sources/Modules/Feature/Sources/Feature.docc", "Projects/Other/Sources/Other.docc"] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(directory),
                                                    withIntermediateDirectories: true)
        }

        // When: the catalogs are found.
        let paths = DocsCatalogs.catalogPaths(root: root, modulesDirectory: Self.modules)

        // Then: only the one under the nested folder, relative to the root.
        #expect(paths == ["Sources/Modules/Feature/Sources/Feature.docc"])
    }

    @Test("the showcase README names the flow folder inside the configured modules folder")
    func showcaseReadme() {
        // Given: a README for a run in a repository with a nested modules folder.
        let readme = ShowcaseReadme(capture: ShowcaseCapture(canvas: .iPadLandscape, date: "2026-11-02"),
                                    device: "iPad Pro 13-inch (M5), iOS 27.2",
                                    pose: nil,
                                    appearance: .light,
                                    native: false,
                                    screenshots: [],
                                    modulesDirectory: Self.modules)

        // When/Then: the flow's path starts with the folder.
        #expect(readme.text.contains("(`Sources/Modules/Application/UITests/UserFlows/`)"))
    }
}
