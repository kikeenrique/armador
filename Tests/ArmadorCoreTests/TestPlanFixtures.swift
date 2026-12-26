//
//  TestPlanFixtures.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation

/// In-memory test plans and a passing repository for the `TestPlanCheck` suites: every plan is built
/// as the JSON Xcode writes and read back through ``TestPlanFile``, so the fixtures exercise the same
/// decoding the command does.
enum TestPlanFixtures {
    static let projectName = "ExampleApp.xcodeproj"
    static let container = "container:ExampleApp.xcodeproj"
    static let tag = ".integrationContract"

    /// `Projects/`: two modules and a folder without `Sources/`, which the convention ignores.
    static let modules: [String: Set<String>] = [
        "Feature": ["Sources", "Tests", "SnapshotTests"],
        "Application": ["Sources", "Tests", "AccessibilityTests", "UITests"],
        "tools": ["Tests"]
    ]

    /// A parts file that breaks none of `TestPartsFile`'s rules.
    static let partsFile = """
    { "scheme": "ExampleApp-Tests", "groups": [
      { "name": "ui", "parts": [ { "name": "phone", "runs": [ { "label": "UI", "plan": "UITests", "erase": true } ] } ] }
    ] }
    """

    /// The Showcase plan's passing configurations: each orientation repeats the switch beside its own
    /// orientation, `Window` passes nothing and keeps no screen capture.
    static var showcaseConfigurations: [[String: Any]] {
        [
            configuration("Portrait", options: ["commandLineArgumentEntries": [
                ["argument": TestPlanCheck.showcaseSwitch], ["argument": "-showcaseOrientation portrait"]
            ]]),
            configuration("Landscape", options: ["commandLineArgumentEntries": [
                ["argument": TestPlanCheck.showcaseSwitch], ["argument": "-showcaseOrientation landscape"]
            ]]),
            configuration("Window", options: ["uiTestingScreenshotsLifetime": "keepNever"])
        ]
    }

    /// The UITests plan's passing configurations: the capture kept on the simulators, off on the Mac.
    static var uiTestsConfigurations: [[String: Any]] {
        [
            configuration("ScreenCapture"),
            configuration("NoScreenCapture", options: ["uiTestingScreenshotsLifetime": "keepNever"])
        ]
    }

    /// The launch argument the passing OnRequest plan's tests skip without.
    static let onRequestArgument = "-runOnRequestTests YES"

    /// The seven plan files of a repository that passes every rule, by plan name.
    static var passingPlans: [String: String] {
        [
            "Logic": json(entries: [
                entry("FeatureTests", parallel: true, skippedTags: [tag]),
                entry("ApplicationTests", parallel: true, skippedTags: [tag])
            ]),
            "Snapshot": json(entries: [entry("FeatureSnapshotTests")]),
            "Accessibility": json(entries: [entry("ApplicationAccessibilityTests")]),
            "UITests": json(entries: [entry("ApplicationUITests")], configurations: uiTestsConfigurations),
            "Contract": json(entries: [entry("FeatureTests", selectedTags: [tag])]),
            "Showcase": json(entries: [entry("ApplicationUITests")],
                             options: options(arguments: [TestPlanCheck.showcaseSwitch]),
                             configurations: showcaseConfigurations),
            "OnRequest": json(entries: [entry("ApplicationUITests")],
                              options: options(arguments: [onRequestArgument]),
                              configurations: uiTestsConfigurations)
        ]
    }

    /// One `testTargets` entry; every key left at its passing value unless given.
    static func entry(_ target: String,
                      parallel: Bool? = false,
                      selectedTags: [String] = [],
                      skippedTags: [String] = [],
                      container: String = container,
                      identifier: String = "0000",
                      selectedTests: [String] = [],
                      skippedTests: [String] = [],
                      enabled: Bool? = nil) -> [String: Any] {
        var entry: [String: Any] = ["target": ["containerPath": container, "identifier": identifier, "name": target]]
        entry["enabled"] = enabled
        if let parallel {
            entry["parallelizable"] = parallel
        }
        if !selectedTags.isEmpty {
            entry["selectedTags"] = ["tags": selectedTags]
        }
        if !skippedTags.isEmpty {
            entry["skippedTags"] = ["tags": skippedTags]
        }
        if !selectedTests.isEmpty {
            entry["selectedTests"] = selectedTests
        }
        if !skippedTests.isEmpty {
            entry["skippedTests"] = skippedTests
        }
        return entry
    }

    /// A `defaultOptions` / configuration `options` object; the passing tuning unless given.
    static func options(arguments: [String] = [],
                        coverage: Bool? = true,
                        timeouts: Bool? = true,
                        defaultAllowance: Double? = 120,
                        maximumAllowance: Double? = 300,
                        diagnostics: String? = "Never",
                        repetition: String? = nil,
                        interop: String? = "complete") -> [String: Any] {
        var options: [String: Any] = [:]
        options["testInteropMode"] = interop
        options["codeCoverage"] = coverage
        options["testTimeoutsEnabled"] = timeouts
        options["defaultTestExecutionTimeAllowance"] = defaultAllowance
        options["maximumTestExecutionTimeAllowance"] = maximumAllowance
        options["diagnosticCollectionPolicy"] = diagnostics
        options["testRepetitionMode"] = repetition
        if !arguments.isEmpty {
            options["commandLineArgumentEntries"] = arguments.map { ["argument": $0] }
        }
        return options
    }

    /// One configuration of a plan.
    static func configuration(_ name: String, options: [String: Any] = [:]) -> [String: Any] {
        ["id": UUID().uuidString, "name": name, "options": options]
    }

    /// The plan file's text.
    static func json(entries: [[String: Any]],
                     options: [String: Any] = options(),
                     configurations: [[String: Any]] = [configuration("Default")],
                     version: Int = 1) -> String {
        let object: [String: Any] = [
            "configurations": configurations,
            "defaultOptions": options,
            "testTargets": entries,
            "version": version
        ]
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// The plan `name` built from the same arguments as ``json(entries:options:configurations:version:)``.
    static func plan(_ name: String,
                     entries: [[String: Any]],
                     options: [String: Any] = options(),
                     configurations: [[String: Any]] = [configuration("Default")],
                     version: Int = 1) throws -> TestPlanFile {
        try TestPlanFile(name: name,
                         json: json(entries: entries, options: options, configurations: configurations, version: version))
    }

    /// The passing repository, with `plans` replacing the passing plan texts.
    static func check(plans: [String: String] = passingPlans,
                      modules: [String: Set<String>] = modules,
                      partsFile: String? = partsFile,
                      manifests: [String: String] = ["Project.swift": "let project = Project(name: \"ExampleApp\")"],
                      unknownPlans: [String] = [])
        -> TestPlanCheck {
        TestPlanCheck(plans: plans,
                      modules: modules,
                      partsFile: partsFile,
                      manifests: manifests,
                      projectName: projectName,
                      unknownPlans: unknownPlans)
    }
}
