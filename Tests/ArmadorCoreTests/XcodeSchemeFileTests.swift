//
//  XcodeSchemeFileTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("Generated scheme files")
struct XcodeSchemeFileTests {
    @Test("An app target's scheme builds and archives the app; its launch action counts for nothing")
    func appScheme() throws {
        // Given: the scheme Tuist writes for an app target. When: it is parsed.
        let file = try #require(XcodeSchemeFile.parse(SchemeFileFixtures.app))

        // Then: one built, archived target and no test.
        #expect(file == XcodeSchemeFile(buildTargets: ["ExampleApp"], archivedTargets: ["ExampleApp"]))
    }

    @Test("A test scheme lists its testables, a skipped one left out, and its plans without `container:`")
    func testScheme() throws {
        // Given: the scheme grouping the app's tests. When: it is parsed.
        let file = try #require(XcodeSchemeFile.parse(SchemeFileFixtures.tests))

        // Then: built targets not archived, three tests, one plan.
        #expect(file.buildTargets == ["ExampleKitTests", "ExampleUITests"])
        #expect(file.archivedTargets.isEmpty)
        #expect(file.testTargets == ["ExampleKitTests", "ExampleKitSnapshotTests", "ExampleUITests"])
        #expect(file.testPlans == ["Plans/Unit.xctestplan"])
    }

    @Test("A document that is not a scheme reads as nothing", arguments: ["not xml at all <", "<Workspace/>", ""])
    func notAScheme(text: String) {
        // Given / When / Then: no scheme.
        #expect(XcodeSchemeFile.parse(Data(text.utf8)) == nil)
    }

    @Test("A test plan path is made repository-relative from the container's folder")
    func testPlanPath() throws {
        // Given: the test scheme of a project in `Apps/Example`.
        let file = try #require(XcodeSchemeFile.parse(SchemeFileFixtures.tests))

        // When: it is gathered.
        let scheme = GatheredScheme(name: "Example", file: file, containerDirectory: "Apps/Example")

        // Then: the plan hangs from the project's folder.
        #expect(scheme.testPlans == ["Apps/Example/Plans/Unit.xctestplan"])
    }

    @Test("Every shared scheme of a container is read, sorted; Tuist's Generate Project and other files are not")
    func folder() throws {
        // Given: a project's shared schemes folder with two schemes, Tuist's own one and a stray file.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("schemes-\(UUID().uuidString)")
        let container = root.appendingPathComponent("Example.xcodeproj")
        let folder = container.appendingPathComponent(GatheredScheme.schemesFolder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try SchemeFileFixtures.kit.write(to: folder.appendingPathComponent("ExampleKit.xcscheme"))
        try SchemeFileFixtures.app.write(to: folder.appendingPathComponent("ExampleApp.xcscheme"))
        try SchemeFileFixtures.app.write(to: folder.appendingPathComponent("Generate Project.xcscheme"))
        try Data("note".utf8).write(to: folder.appendingPathComponent("README"))

        // When: the folder is read.
        let schemes = GatheredScheme.generated(in: container, containerDirectory: "")

        // Then: the two app schemes, by name; a container without the folder gives none.
        #expect(schemes.map(\.name) == ["ExampleApp", "ExampleKit"])
        #expect(GatheredScheme.generated(in: root.appendingPathComponent("Other.xcodeproj"), containerDirectory: "")
            .isEmpty)
    }

    @Test("With no scheme in the workspace, generate says where it looked and to run mise run generate")
    func missingSchemes() {
        // Given / When: the lines for a workspace in `Apps`.
        let lines = GenerateInvocation.missingSchemesLines(tuistDirectory: "Apps", workspaceName: "Example")

        // Then: the workspace is named and the remedy given.
        #expect(lines.first?.contains("Apps/Example.xcworkspace") == true)
        #expect(lines.last?.contains("mise run generate") == true)
    }
}
