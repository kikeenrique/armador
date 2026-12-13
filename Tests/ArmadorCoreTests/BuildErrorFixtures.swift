//
//  BuildErrorFixtures.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A real `errors[]` entry xcsift produced for a visionOS UI-lane build that compiled and failed one
/// test: a test assertion listed as a build error.
enum BuildErrorFixtures {
    static let testMethod = "testDetailDocumentPassesAuditAtEveryScrollOffset"

    /// The assertion as the bundle records it — the `Failure Message` node's text.
    static let assertionMessage = #"XCTAssertGreaterThan failed: ("1") is not greater than ("1") - "#
        + "The document never scrolled, so only ONE offset was audited — the test would be vacuous"

    /// The same assertion as xcsift's `errors[]` carries it — with XCTest's `-[Class method] : ` prefix.
    static let xcsiftErrorMessage = "-[ApplicationUITests.DetailWindowUITests \(testMethod)] : \(assertionMessage)"

    static let file = "/repo/Projects/Application/UITests/UserFlows/DetailWindowUITests.swift"
}
