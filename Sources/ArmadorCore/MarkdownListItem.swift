//
//  MarkdownListItem.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A list-item marker line, as `MarkdownLine.listItem(_:)` reads it.
struct MarkdownListItem {
    let markerIndent: Int
    let contentIndent: Int
    let isOrdered: Bool
    let number: Int
    let content: Substring
}
