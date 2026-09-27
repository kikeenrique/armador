//
//  XcresultFailureMessage.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One `Failure Message` node under a `Test Case` of `xcresulttool get test-results tests` (TC-106): the
//  issue's text and, when the bundle recorded one, its source location. Parsed by ``XcresultTestCases``.
//
//  Measured with the pinned Xcode on 2026-09-27 (a scratch package with failing XCTest and Swift Testing
//  tests, run by the pinned `xcodebuild`): `name` is the message (`XCTAssertEqual failed: ("1") is not
//  equal to ("2") - one is not two`, or Swift Testing's `Expectation failed: value == 4\nvalue → 3: …`),
//  and `sourceLocation` is `{filePath, lineNumber}` with an ABSOLUTE path. A test that failed twice has
//  two such children; a retried or parameterized test carries them under its `Repetition` / `Arguments`
//  children instead.
//

import Foundation

public struct XcresultFailureMessage: Sendable, Equatable {
    /// The issue text, possibly several lines.
    public let message: String
    /// The absolute source path, when the bundle recorded a location.
    public let file: String?
    /// The 1-based line, when the bundle recorded a location.
    public let line: Int?

    public init(message: String, file: String? = nil, line: Int? = nil) {
        self.message = message
        self.file = file
        self.line = line
    }
}
