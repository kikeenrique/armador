//
//  TestResultsSummaryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestResultsSummary")
struct TestResultsSummaryTests {
    @Test("reads totalTestCount from xcresulttool summary JSON")
    func readsCount() {
        // Given: an `xcresulttool` summary carrying a count.
        let json = Data(#"{"totalTestCount": 42, "result": "Passed"}"#.utf8)
        // When/Then: the count is read.
        #expect(TestResultsSummary.totalTestCount(fromJSON: json) == 42)
    }

    @Test("zero tests is reported as zero, not nil")
    func zeroCount() {
        // Given/When/Then: a zero count reads as 0, not as unknown.
        #expect(TestResultsSummary.totalTestCount(fromJSON: Data(#"{"totalTestCount": 0}"#.utf8)) == 0)
    }

    @Test("malformed or field-less JSON returns nil")
    func malformed() {
        // Given/When/Then: text that is not JSON, and JSON without the field, both read as unknown.
        #expect(TestResultsSummary.totalTestCount(fromJSON: Data("not json".utf8)) == nil)
        #expect(TestResultsSummary.totalTestCount(fromJSON: Data("{}".utf8)) == nil)
    }
}
