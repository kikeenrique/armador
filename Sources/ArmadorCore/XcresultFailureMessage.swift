//
//  XcresultFailureMessage.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One `Failure Message` node under a `Test Case` of `xcresulttool get test-results tests`: the node's
/// `name` is the issue's text and its `sourceLocation` an absolute `{filePath, lineNumber}`. Parsed by
/// ``XcresultTestCases``.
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
