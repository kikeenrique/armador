//
//  MarkdownFinding.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One `markdown-check` finding: the 1-based line, what is wrong, and the line as written.
public struct MarkdownFinding: Equatable, Sendable {
    /// The 1-based line number.
    public let line: Int
    /// The diagnostic, starting with its kind (`indent — …`, `bold span open at end of line …`).
    public let message: String
    /// The source line, untrimmed.
    public let text: String

    public init(line: Int, message: String, text: String) {
        self.line = line
        self.message = message
        self.text = text
    }
}
