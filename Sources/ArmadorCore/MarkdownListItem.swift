//
//  MarkdownListItem.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A list-item marker line, as `MarkdownLine.listItem(_:)` reads it.
struct MarkdownListItem {
    let markerIndent: Int
    let contentIndent: Int
    let isOrdered: Bool
    let number: Int
    let content: Substring
}
