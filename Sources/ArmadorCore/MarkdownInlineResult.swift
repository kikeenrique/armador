//
//  MarkdownInlineResult.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// What one paragraph's inline pass found.
struct MarkdownInlineResult {
    let spans: [MarkdownSpan]
    let unmatched: [MarkdownUnmatchedDelimiter]
}
