//
//  AppsFolderLayoutTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// A repository whose Tuist manifests and modules sit in `Apps/`: the app's targets also compile a shared
/// `Apps/Shared/Sources`, a UI test folder holds one subfolder per platform, and a command-line target
/// builds from a Swift package's `Package/Sources/<target>` outside the modules folder.
@Suite("Modules in Apps/ beside a Swift package")
struct AppsFolderLayoutTests {
    private static let targets = [
        GatheredTarget(name: "App", product: "app", sourceFolders: ["Apps/App/Sources", "Apps/Shared/Sources"]),
        GatheredTarget(name: "Watch", product: "app", sourceFolders: ["Apps/Watch/Sources"]),
        GatheredTarget(name: "WatchIntents",
                       product: "framework",
                       sourceFolders: ["Apps/WatchIntents/Sources", "Apps/Watch/Sources", "Apps/Shared/Sources"]),
        GatheredTarget(name: "Widget",
                       product: "app_extension",
                       sourceFolders: ["Apps/Widget/Sources", "Apps/Shared/Sources"]),
        GatheredTarget(name: "AppCLI", product: "app", sourceFolders: ["Package/Sources/app-cli"]),
        GatheredTarget(name: "AppIOSTests", product: "unit_tests", sourceFolders: ["Apps/App/Tests"]),
        GatheredTarget(name: "AppSnapshotTests", product: "unit_tests", sourceFolders: ["Apps/App/SnapshotTests"]),
        GatheredTarget(name: "AppAccessibilityTests",
                       product: "unit_tests",
                       sourceFolders: ["Apps/App/AccessibilityTests"]),
        GatheredTarget(name: "AppIOSUITests",
                       product: "ui_tests",
                       sourceFolders: ["Apps/App/UITests/Shared", "Apps/App/UITests/iOS"])
    ]

    /// The folders `check-test-plans` reads under `Apps/`: each module with its kind folders, and the
    /// workspace folder Tuist leaves beside them.
    private static let modules: [String: Set<String>] = [
        "App": ["Sources", "Resources", "Tests", "SnapshotTests", "AccessibilityTests", "UITests", "Derived"],
        "Shared": ["Sources"],
        "Watch": ["Sources"],
        "WatchIntents": ["Sources"],
        "Widget": ["Sources"],
        "App.xcworkspace": ["xcshareddata"]
    ]

    private static var facts: GatheredFacts {
        let project = GatheredProject(name: "App",
                                      path: "Apps/App",
                                      organizationName: nil,
                                      targets: targets,
                                      schemes: [GatheredScheme(name: "App", buildTargets: ["App"])])
        return GatheredFacts(armadorVersion: "1.0.0",
                             stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                             tuistDirectory: "Apps",
                             workspaceName: nil,
                             workspaceSchemes: [],
                             projects: [project],
                             organizationName: nil,
                             fileHeaderTemplate: nil,
                             fileHeaderTemplateFile: nil,
                             compatibleXcodeVersions: nil,
                             defaultScheme: "App",
                             tasks: [],
                             taskFiles: [])
    }

    @Test("the modules folder is Apps, the package's target folder left out")
    func modulesFolder() {
        // Given: the gathered targets. When: the folder is derived.
        // Then: Apps, not the default.
        #expect(Self.facts.modulesDirectory == "Apps")
    }

    @Test("check-test-plans finds the module and passes the plans that list its targets by the convention")
    func planCheck() throws {
        // Given: the plans the convention names for the snapshot and accessibility kinds.
        let snapshot = try TestPlanFixtures.plan("Snapshot", entries: [TestPlanFixtures.entry("AppSnapshotTests")])
        let accessibility = try TestPlanFixtures.plan("Accessibility",
                                                      entries: [TestPlanFixtures.entry("AppAccessibilityTests")])

        // When: the expected targets and the membership problems are read with the derived folder.
        let expected = TestPlanCheck.expectedTargets(modules: Self.modules)
        let problems = TestPlanCheck.membershipProblems(plans: ["Snapshot": snapshot, "Accessibility": accessibility],
                                                        expected: expected,
                                                        modulesDirectory: Self.facts.modulesDirectory)

        // Then: one module with all four kinds; the two plans pass; the plans with no file are reported.
        #expect(expected == [
            "Logic": ["AppTests"],
            "Snapshot": ["AppSnapshotTests"],
            "Accessibility": ["AppAccessibilityTests"],
            "UITests": ["AppUITests"]
        ])
        #expect(!problems.contains { $0.hasPrefix("Snapshot") || $0.hasPrefix("Accessibility") })
    }

    @Test("test-matrix places each test source under Apps by module and kind, platform subfolders included")
    func matrixPlace() {
        // Given: the derived folder.
        let folder = Self.facts.modulesDirectory

        // When: a unit test, a snapshot test, a UI test in a platform subfolder and a package file are placed.
        let places = ["Apps/App/Tests/A.swift", "Apps/App/SnapshotTests/A.swift", "Apps/App/UITests/iOS/A.swift"]
            .map { TestMatrix.place(of: $0, modulesDirectory: folder) }
        let package = TestMatrix.place(of: "Package/Sources/app-cli/A.swift", modulesDirectory: folder)

        // Then: each test source in module App with its kind; the package file is no test source.
        #expect(places.map(\.?.kind) == [.unit, .snapshot, .ui])
        #expect(places.map(\.?.module) == ["App", "App", "App"])
        #expect(package == nil)
    }
}
