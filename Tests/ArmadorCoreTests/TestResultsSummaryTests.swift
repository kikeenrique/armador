//
//  TestResultsSummaryTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestResultsSummary")
struct TestResultsSummaryTests {
    @Test("reads totalTestCount from xcresulttool summary JSON")
    func readsCount() {
        let json = Data(#"{"totalTestCount": 42, "result": "Passed"}"#.utf8)
        #expect(TestResultsSummary.totalTestCount(fromJSON: json) == 42)
    }

    @Test("zero tests is reported as zero, not nil")
    func zeroCount() {
        #expect(TestResultsSummary.totalTestCount(fromJSON: Data(#"{"totalTestCount": 0}"#.utf8)) == 0)
    }

    @Test("malformed or field-less JSON returns nil")
    func malformed() {
        #expect(TestResultsSummary.totalTestCount(fromJSON: Data("not json".utf8)) == nil)
        #expect(TestResultsSummary.totalTestCount(fromJSON: Data("{}".utf8)) == nil)
    }
}
