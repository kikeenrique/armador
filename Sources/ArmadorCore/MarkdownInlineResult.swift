//
//  MarkdownInlineResult.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What one paragraph's inline pass found.
struct MarkdownInlineResult {
    let spans: [MarkdownSpan]
    let unmatched: [MarkdownUnmatchedDelimiter]
}
