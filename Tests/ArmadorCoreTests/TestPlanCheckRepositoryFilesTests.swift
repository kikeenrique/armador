//
//  TestPlanCheckRepositoryFilesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The repository-file rules of `armador check-test-plans`: the parts file, when there is one, and the
/// Tuist manifests.
@Suite("TestPlanCheck — TestParts.json and the Tuist manifests")
struct TestPlanCheckRepositoryFilesTests {
    @Test("an absent parts file is no problem, and a valid one none either")
    func partsFilePasses() {
        // Given/When/Then: no file, and the passing file.
        #expect(TestPlanCheck.partsFileProblems(nil).isEmpty)
        #expect(TestPlanCheck.partsFileProblems(TestPlanFixtures.partsFile).isEmpty)
    }

    @Test("a parts file that does not decode is reported as unreadable")
    func partsFileUnreadable() {
        // Given/When: a file that is not JSON.
        let problems = TestPlanCheck.partsFileProblems("not json")

        // Then: one problem names it.
        #expect(problems.count == 1)
        #expect(problems.first?.hasPrefix("TestParts.json: not a test-parts file") == true, "\(problems)")
    }

    @Test("a parts file that breaks a rule reports each problem under its name")
    func partsFileBreaksARule() {
        // Given/When: a file with no scheme and no group.
        let problems = TestPlanCheck.partsFileProblems(#"{ "scheme": "", "groups": [] }"#)

        // Then: both rules are named.
        #expect(problems == ["TestParts.json: the file names no scheme", "TestParts.json: the file has no group"])
    }

    @Test("a parts file under another name is checked by the same rules and named by its own path")
    func partsFileUnderAnotherName() {
        // Given: the path `test-parts --file` was given, and a file that breaks a rule and one that does
        // not decode.
        let path = "Config/DeviceParts.json"

        // When: the parts-file rule runs on each under that path.
        let broken = TestPlanCheck.partsFileProblems(#"{ "scheme": "", "groups": [] }"#, path: path)
        let unreadable = TestPlanCheck.partsFileProblems("not json", path: path)

        // Then: every problem names that path, never TestParts.json, and the passing file still passes.
        #expect(broken == ["\(path): the file names no scheme", "\(path): the file has no group"])
        #expect(unreadable.count == 1)
        #expect(unreadable.first?.hasPrefix("\(path): not a test-parts file") == true, "\(unreadable)")
        #expect(TestPlanCheck.partsFileProblems(TestPlanFixtures.partsFile, path: path).isEmpty)
    }

    @Test("manifests that generate no skip list pass; each that does is reported, per spelling")
    func manifests() {
        // Given: one clean manifest, one with a scheme skip list, one building the flag.
        let files = [
            "Project.swift": "let project = Project(name: \"App\")",
            "Tuist/ProjectDescriptionHelpers/Scheme.swift": ".testAction(skippedTests: [\"Suite\"])",
            "Tuist.swift": "let arguments = [\"-" + "skip-testing:Suite\"]"
        ]

        // When: the manifest rule runs.
        let problems = TestPlanCheck.manifestProblems(files)

        // Then: the two offending files are named, in path order.
        #expect(problems == [
            "Tuist.swift builds a -skip-testing: argument",
            "Tuist/ProjectDescriptionHelpers/Scheme.swift generates a skippedTests list into a scheme test action"
        ])
        #expect(TestPlanCheck.manifestProblems(["Project.swift": files["Project.swift"] ?? ""]).isEmpty)
    }

    @Test("a comment that names either spelling is no problem; a string literal holding the flag still is")
    func manifestCommentsAreNotRead() {
        // Given: one manifest naming both spellings only in line and block comments, one passing the flag
        // in a string literal that itself holds `//`.
        let flag = "-" + "skip-testing:"
        let files = [
            "Project.swift": """
            // No skippedTests here, and no \(flag) either.
            /* A block comment: skippedTests, \(flag)Suite
               /* nested */ still a comment: skippedTests */
            let project = Project(name: "App")
            """,
            "Tuist.swift": "let arguments = [\"// \(flag)Suite\"]"
        ]

        // When: the manifest rule runs.
        let problems = TestPlanCheck.manifestProblems(files)

        // Then: only the string literal is reported.
        #expect(problems == ["Tuist.swift builds a -skip-testing: argument"])
    }
}
