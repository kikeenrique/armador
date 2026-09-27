//
//  BuildErrorFixtures.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The real `errors[]` entry xcsift produced for a green visionOS UI-lane build with one failed test
//  (`build/TestSummary-UITests-visionOS.md`, 2026-09-27): a test assertion listed as a build error.
//

enum BuildErrorFixtures {
    static let testMethod = "testDetailDocumentPassesAuditAtEveryScrollOffset"

    /// The assertion as the bundle records it — the `Failure Message` node's text.
    static let assertionMessage = #"XCTAssertGreaterThan failed: ("1") is not greater than ("1") - "#
        + "The document never scrolled, so only ONE offset was audited — the test would be vacuous"

    /// The same assertion as xcsift's `errors[]` carries it — with XCTest's `-[Class method] : ` prefix.
    static let xcsiftErrorMessage = "-[ApplicationUITests.DetailWindowUITests \(testMethod)] : \(assertionMessage)"

    static let file = "/repo/Projects/Application/UITests/UserFlows/DetailWindowUITests.swift"
}
