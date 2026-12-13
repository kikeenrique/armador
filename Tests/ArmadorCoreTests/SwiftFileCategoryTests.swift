//
//  SwiftFileCategoryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("SwiftFileCategory")
struct SwiftFileCategoryTests {
    @Test("classifies every directory shape the repo actually contains", arguments: [
        // Production: a module's shipped sources.
        ("Projects/DesignSystem/Sources/Components/Chip.swift", SwiftFileCategory.production),
        ("Projects/Application/Sources/App.swift", SwiftFileCategory.production),
        // The documented caveat: test INFRASTRUCTURE is a framework the app graph builds.
        ("Projects/TestsCoreKit/Sources/Snapshot/SnapshotCanvas.swift", SwiftFileCategory.production),
        // Tests: every test-side directory a module owns.
        ("Projects/DesignSystem/Tests/ChipTests.swift", SwiftFileCategory.tests),
        ("Projects/Application/UITests/PanelUITests.swift", SwiftFileCategory.tests),
        ("Projects/DesignSystem/SnapshotTests/ChipSnapshotTests.swift", SwiftFileCategory.tests),
        ("Projects/DesignSystem/AccessibilityTests/ChipAccessibilityTests.swift", SwiftFileCategory.tests),
        ("Projects/AnalyticsKit/Testing/AnalyticsClientMock.swift", SwiftFileCategory.tests),
        ("Projects/FeatureSampleMap/Example/ExampleApp.swift", SwiftFileCategory.tests),
        ("Projects/DesignSystem/AccessibilityHost/HostApp.swift", SwiftFileCategory.tests),
        // Tooling: the manifests, the scripts, and the tool packages whole.
        ("Project.swift", SwiftFileCategory.tooling),
        ("Tuist.swift", SwiftFileCategory.tooling),
        ("Tuist/Package.swift", SwiftFileCategory.tooling),
        ("Tuist/ProjectDescriptionHelpers/Module.swift", SwiftFileCategory.tooling),
        ("scripts/capture-address-search-apple.swift", SwiftFileCategory.tooling),
        ("Projects/tools/Armador/Sources/ArmadorCore/CodeSplit.swift", SwiftFileCategory.tooling),
        ("Projects/tools/Armador/Tests/ArmadorCoreTests/CodeSplitTests.swift", SwiftFileCategory.tooling),
        // A module manifest sits beside the module's directories, not inside one.
        ("Projects/DesignSystem/Project.swift", SwiftFileCategory.tooling),
        // Nothing vanishes: an unrecognised path still lands in a bucket.
        ("somewhere/odd/Stray.swift", SwiftFileCategory.tooling),
        ("Stray.swift", SwiftFileCategory.tooling)
    ])
    func classify(path: String, expected: SwiftFileCategory) {
        // Given: a repo-relative path as `git ls-files` prints it.
        // When/Then: it classifies into the documented bucket.
        #expect(SwiftFileCategory.classify(path: path) == expected, "\(path)")
    }

    @Test("manifests one level down are tooling, from the located paths", arguments: [
        ("Apps/Workspace.swift", SwiftFileCategory.tooling),
        ("Apps/Example/Project.swift", SwiftFileCategory.tooling),
        ("Apps/Kit/Project.swift", SwiftFileCategory.tooling),
        ("Tuist.swift", SwiftFileCategory.tooling),
        ("Tuist/ProjectDescriptionHelpers/Module.swift", SwiftFileCategory.tooling),
        ("Apps/Example/Sources/App.swift", SwiftFileCategory.production),
        ("Apps/Example/Tests/AppTests.swift", SwiftFileCategory.tests)
    ])
    func oneLevelDown(path: String, expected: SwiftFileCategory) {
        // Given: `Tuist/` at the root, and a workspace in `Apps` of two projects that are also the modules.
        let manifests = TuistManifestPaths(tuistDirectory: "Apps",
                                           tuistFolder: "Tuist",
                                           projectDirectories: ["Apps/Example", "Apps/Kit"],
                                           hasWorkspace: true)

        // When/Then: the manifests are tooling and the modules' code keeps its bucket.
        #expect(SwiftFileCategory.classify(path: path, modulesDirectory: "Apps", manifests: manifests) == expected,
                "\(path)")
    }

    @Test("the tool package wins over the module rule, Sources and Tests alike")
    func toolsBeatTheModuleRule() {
        // Given: two paths that would read production/tests under the module rule.
        let sources = "Projects/tools/Armador/Sources/armador/MeasuresCommand.swift"
        let tests = "Projects/tools/Armador/Tests/ReleaseCoreTests/ShellTests.swift"

        // When/Then: both are tooling, because the tool package is checked first.
        #expect(SwiftFileCategory.classify(path: sources) == .tooling)
        #expect(SwiftFileCategory.classify(path: tests) == .tooling)
    }

    @Test("the rule is a total partition — every case is reachable and nothing returns nothing")
    func totalPartition() {
        // Given: one path per bucket.
        let paths = [
            "Projects/DesignSystem/Sources/A.swift",
            "Projects/DesignSystem/Tests/A.swift",
            "Project.swift"
        ]

        // When: each is classified.
        let categories = Set(paths.map { SwiftFileCategory.classify(path: $0) })

        // Then: all three buckets are covered by the enum's own case list.
        #expect(categories == Set(SwiftFileCategory.allCases))
    }
}
