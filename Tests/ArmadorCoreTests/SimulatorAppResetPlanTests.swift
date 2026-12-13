//
//  SimulatorAppResetPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The in-place reset of `armador test-parts` (`erase: true`), the parts file's `erase` values, and the
/// bundle identifiers a scheme installs.
@Suite("SimulatorAppResetPlan and the parts file's erase values")
struct SimulatorAppResetPlanTests {
    @Test("the reset uninstalls and resets the privacy of each identifier, then resets the keychain, never a shutdown")
    func steps() {
        // Given: a booted device and an app with one extension.
        let plan = SimulatorAppResetPlan(udid: "DEVICE", bundleIdentifiers: ["com.example.app", "com.example.app.widget"])

        // When: the steps are listed.
        let steps = plan.steps

        // Then: simctl subcommands in their help's argument order, only the keychain reset not tolerated.
        #expect(steps.map(\.arguments) == [
            ["simctl", "uninstall", "DEVICE", "com.example.app"],
            ["simctl", "privacy", "DEVICE", "reset", "all", "com.example.app"],
            ["simctl", "uninstall", "DEVICE", "com.example.app.widget"],
            ["simctl", "privacy", "DEVICE", "reset", "all", "com.example.app.widget"],
            ["simctl", "keychain", "DEVICE", "reset"]
        ])
        #expect(steps.allSatisfy { $0.executable == "xcrun" })
        #expect(steps.map(\.tolerateFailure) == [true, true, true, true, false])
        #expect(!steps.contains { $0.arguments.contains("shutdown") || $0.arguments.contains("erase") })
    }

    @Test("erase reads true as the in-place reset, \"device\" as the factory erase, and false or absent as none",
          arguments: [
              (#"{ "label": "L", "plan": "P", "erase": true }"#, TestPartReset.app),
              (#"{ "label": "L", "plan": "P", "erase": "device" }"#, TestPartReset.device),
              (#"{ "label": "L", "plan": "P", "erase": false }"#, TestPartReset.none),
              (#"{ "label": "L", "plan": "P" }"#, TestPartReset.none)
          ])
    func eraseValues(json: String, expected: TestPartReset) throws {
        // Given/When: one run decoded.
        let run = try JSONDecoder().decode(TestPartRun.self, from: Data(json.utf8))

        // Then: the reset it asks for.
        #expect(run.erase == expected)
    }

    @Test("an erase string other than \"device\" is refused")
    func unknownEraseString() {
        // Given/When/Then: a misspelt value fails to decode instead of silently meaning something.
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(TestPartRun.self,
                                     from: Data(#"{ "label": "L", "plan": "P", "erase": "factory" }"#.utf8))
        }
    }

    @Test("a scheme installs its app and the extensions under the app's identifier, not its frameworks or tests")
    func installedBundleIdentifiers() {
        // Given: an app scheme, its embedded widget (not listed by the scheme), a framework, a test bundle
        // and another app's extension.
        let targets = [
            GatheredTarget(name: "ExampleApp", product: "app", bundleId: "com.example.app"),
            GatheredTarget(name: "ExampleWidget", product: "app_extension", bundleId: "com.example.app.widget"),
            GatheredTarget(name: "ExampleKit", product: "framework", bundleId: "com.example.kit"),
            GatheredTarget(name: "ExampleAppTests", product: "unit_tests", bundleId: "com.example.app.tests"),
            GatheredTarget(name: "OtherWidget", product: "app_extension", bundleId: "com.example.other.widget")
        ]
        let project = GatheredProject(name: "Example",
                                      path: "",
                                      organizationName: nil,
                                      targets: targets,
                                      schemes: [GatheredScheme(name: "Example", buildTargets: ["ExampleApp", "ExampleKit"])])
        let facts = GatheredFacts(armadorVersion: "1.0.0",
                                  stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                                  tuistDirectory: "",
                                  workspaceName: nil,
                                  workspaceSchemes: [],
                                  projects: [project],
                                  organizationName: nil,
                                  fileHeaderTemplate: nil,
                                  fileHeaderTemplateFile: nil,
                                  compatibleXcodeVersions: nil,
                                  defaultScheme: "Example",
                                  tasks: [],
                                  taskFiles: [])

        // When: the scheme's installed identifiers are asked for.
        let identifiers = facts.installedBundleIdentifiers(ofScheme: "Example")

        // Then: the app first, then its widget; an unknown scheme installs nothing.
        #expect(identifiers == ["com.example.app", "com.example.app.widget"])
        #expect(facts.installedBundleIdentifiers(ofScheme: "Missing").isEmpty)
    }
}
