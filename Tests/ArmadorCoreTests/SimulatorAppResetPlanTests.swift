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
    /// A target with its Tuist product, bundle identifier and destinations.
    private static func target(_ name: String,
                               _ product: String,
                               _ bundleId: String,
                               _ destinations: [String]) -> GatheredTarget {
        GatheredTarget(name: name, product: product, bundleId: bundleId, destinations: destinations)
    }

    /// Facts holding one project with `targets` and `schemes`, the first scheme the default.
    private static func facts(targets: [GatheredTarget], schemes: [GatheredScheme]) -> GatheredFacts {
        let project = GatheredProject(name: "Example", path: "", organizationName: nil, targets: targets, schemes: schemes)
        return GatheredFacts(armadorVersion: "1.0.0",
                             stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                             tuistDirectory: "",
                             workspaceName: nil,
                             workspaceSchemes: [],
                             projects: [project],
                             organizationName: nil,
                             fileHeaderTemplate: nil,
                             fileHeaderTemplateFile: nil,
                             compatibleXcodeVersions: nil,
                             defaultScheme: schemes.first?.name ?? "",
                             tasks: [],
                             taskFiles: [])
    }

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

    @Test("on a watch the app's scheme installs its embedded watch app, the watch's extensions and UI-test runner")
    func watchInstalledBundleIdentifiers() {
        // Given: the shape an iOS app that embeds a watch app gathers: the app's scheme builds the iOS app
        // only; the watch app is an app of its own, under the iOS app's identifier, built by its own scheme
        // with the watch UI tests; a Mac-only sibling app shares the prefix and a platform with the iOS app.
        let targets = [
            Self.target("ExampleApp", "app", "com.example.app", ["iPhone", "mac"]),
            Self.target("ExampleWatch", "app", "com.example.app.watch", ["appleWatch"]),
            Self.target("ExampleWatchKit", "framework", "com.example.app.watch.kit", ["appleWatch"]),
            Self.target("ExampleWatchWidget", "app_extension", "com.example.app.watch.widget", ["appleWatch"]),
            Self.target("ExampleWidget", "app_extension", "com.example.app.widget", ["iPhone", "mac"]),
            Self.target("ExampleMacTool", "app", "com.example.app.tool", ["mac"]),
            Self.target("ExampleUITests", "ui_tests", "com.example.app.ios-ui-tests", ["iPhone"]),
            Self.target("ExampleWatchUITests", "ui_tests", "com.example.app.watch-ui-tests", ["appleWatch"])
        ]
        let schemes = [
            GatheredScheme(name: "Example", buildTargets: ["ExampleApp"], testTargets: ["ExampleUITests"]),
            GatheredScheme(name: "ExampleWatch", buildTargets: ["ExampleWatch"], testTargets: ["ExampleWatchUITests"])
        ]
        let facts = Self.facts(targets: targets, schemes: schemes)

        // When: the app's scheme is asked what it installs on a watch and on the companion phone.
        let watch = facts.installedBundleIdentifiers(ofScheme: "Example", platform: .watchOS)
        let phone = facts.installedBundleIdentifiers(ofScheme: "Example", platform: .iOS)

        // Then: on the watch, the watch app, its widget and the runner xcodebuild installs for the watch UI
        // tests; on the phone, the iOS app, its widget and its runner. Never the Mac-only sibling app.
        #expect(watch == ["com.example.app.watch", "com.example.app.watch.widget", "com.example.app.watch-ui-tests.xctrunner"])
        #expect(phone == ["com.example.app", "com.example.app.widget", "com.example.app.ios-ui-tests.xctrunner"])
        // And the watch app's own scheme lists the same on the watch.
        #expect(facts.installedBundleIdentifiers(ofScheme: "ExampleWatch", platform: .watchOS) == watch)
    }
}
