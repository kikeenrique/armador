//
//  GatheredFactsTVTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("GatheredFacts of an app that builds for tvOS")
struct GatheredFactsTVTests {
    /// A project in the shape `tuist dump project` prints: an app for the iPhone and the TV, and its TV
    /// UI tests.
    private static let projectJSON = """
    {
      "name": "Example",
      "targets": [
        {"bundleId": "com.example.app", "deploymentTargets": {"iOS": "26.0", "tvOS": "26.0"},
         "destinations": ["iPhone", "appleTv"], "name": "ExampleApp", "product": "app"},
        {"bundleId": "com.example.app.shelf", "deploymentTargets": {"tvOS": "26.0"},
         "destinations": ["appleTv"], "name": "ExampleShelf", "product": "tv_top_shelf_extension"},
        {"bundleId": "com.example.app.tv-ui-tests", "deploymentTargets": {"tvOS": "26.0"},
         "destinations": ["appleTv"], "name": "ExampleTVUITests", "product": "ui_tests"}
      ]
    }
    """

    private func facts() throws -> GatheredFacts {
        let dump = try JSONDecoder().decode(TuistProjectDump.self, from: Data(Self.projectJSON.utf8))
        let scheme = SchemeFileFixtures.scheme(entries: [SchemeFileFixtures.entry("ExampleApp")],
                                               testables: [SchemeFileFixtures.testable("ExampleTVUITests")],
                                               runnable: "ExampleApp")
        let file = try #require(XcodeSchemeFile.parse(scheme))
        let tuist = GatheredTuistInputs(
            tuistDirectory: "",
            workspace: nil,
            config: TuistConfigDump(compatibleXcodeVersions: nil),
            projects: [(path: "", dump: dump)],
            workspaceSchemes: [],
            projectSchemes: ["": [GatheredScheme(name: "Example", file: file, containerDirectory: "")]]
        )
        return GatheredFacts.gather(armadorVersion: "1.0.0",
                                    tuist: tuist,
                                    tasks: [],
                                    taskFiles: [],
                                    stamp: GeneratedFactsStamp(contents: [:], miseSide: []))
    }

    @Test("the .appleTv destination and the tvOS deployment target make tvOS a platform of the scheme")
    func scheme() throws {
        // Given: the project's facts.
        let facts = try facts()

        // When: its default scheme is resolved.
        let scheme = try #require(facts.defaultSchemeFacts)

        // Then: tvOS beside iOS, its deployment target, its UI tests, and nothing left as unsupported.
        #expect(scheme.platforms == [.iOS, .tvOS])
        #expect(scheme.deploymentTargets == ["iOS": "26.0", "tvOS": "26.0"])
        #expect(scheme.testTargets == [.ui: ["ExampleTVUITests"]])
        #expect(scheme.unsupportedDestinations.isEmpty)
        #expect(facts.appContext.testedPlatforms == [.iOS, .tvOS])
    }

    @Test("on the TV the scheme installs its app, its top shelf extension and its UI-test runner")
    func installed() throws {
        // Given: the project's facts.
        let facts = try facts()

        // When / Then: what `sim-reset tvos` uninstalls, and none of the TV's bundles on the phone.
        #expect(facts.installedBundleIdentifiers(ofScheme: "Example", platform: .tvOS)
            == ["com.example.app", "com.example.app.shelf", "com.example.app.tv-ui-tests.xctrunner"])
        #expect(facts.installedBundleIdentifiers(ofScheme: "Example", platform: .iOS) == ["com.example.app"])
    }
}
