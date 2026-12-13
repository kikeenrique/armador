//
//  MarkdownSpan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One matched inline span of a paragraph, by the 0-based source lines it opens and closes on.
struct MarkdownSpan {
    let kind: MarkdownSpanKind
    let startLine: Int
    let endLine: Int
    /// A code span whose content is only whitespace: an inner run of the same length closed it.
    var isBlankCode = false
    /// The backtick run that opened a code span; Xcode's preview mis-renders any run over 1.
    var openingRun = 1
}
