//
//  TestRunBuildErrorsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("TestRunBuildErrors")
struct TestRunBuildErrorsTests {
    @Test("XCTest's issue-report prefix is recognised on the real assertion line")
    func recognisesXCTestShape() {
        // Given/When/Then:the real xcsift errors[] message has XCTest's `-[Class method] : ` shape.
        #expect(TestRunBuildErrors.hasXCTestIssueShape(BuildErrorFixtures.xcsiftErrorMessage))
    }

    @Test("Compiler, tool and lint diagnostics are not taken for a test issue", arguments: [
        "cannot find 'undefinedThing' in scope",
        "linker command failed with exit code 1 (use -v to see invocation)",
        "(docComments) Use doc comments for API declarations, otherwise use regular comments.",
        "-[Foo] : not a selector",
        "-[Foo bar baz] : three words",
        "instance method '-[Foo bar]' : mentions a selector mid-message"
    ])
    func rejectsOtherShapes(message: String) {
        // Given/When/Then:a diagnostic that does not open with `-[Class method] : ` is kept.
        #expect(!TestRunBuildErrors.hasXCTestIssueShape(message), "\(message)")
    }

    @Test("An error whose message is a failure xcsift's failed_tests already lists is dropped, whatever its shape")
    func dropsKnownFailureMessage() {
        // Given: no bundle, a failed_tests entry, and errors[] repeating its message with an unknown prefix.
        let failure = "Expectation failed: a == b"
        let report = XcsiftTestReport(failedTests: [.init(test: "Mod.Suite testX", message: failure)],
                                      buildErrors: [
                                          .init(message: "Suite testX : \(failure)"),
                                          .init(message: failure),
                                          .init(message: "cannot find 'x' in scope")
                                      ])

        // When: the section's errors are selected.
        let errors = TestRunBuildErrors(bundle: nil, report: report, repositoryRoot: "/repo").errors

        // Then: only the compiler error is left.
        #expect(errors == [.init(message: "cannot find 'x' in scope")])
    }

    @Test("A bundle that records a test hides every error, even one that looks like a compiler diagnostic")
    func bundleWithTestsHidesSection() {
        // Given: a bundle with one passing test, and a non-test error in xcsift's list.
        let bundle = XcresultTestCases([.init(identifierURL: "", identifier: "S/t()", name: "t()", result: "Passed")])
        let report = XcsiftTestReport(buildErrors: [.init(message: "(indent) Indent code", file: "/repo/F.swift", line: 3)])

        // When: the section is built.
        let buildErrors = TestRunBuildErrors(bundle: bundle, report: report, repositoryRoot: "/repo")

        // Then: the build compiled, so there is no section.
        #expect(buildErrors.bundleShowsBuildSucceeded)
        #expect(buildErrors.lines.isEmpty)
    }
}
