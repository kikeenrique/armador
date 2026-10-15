//
//  MarkdownFence.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// An open code fence: its character and run length, which the closing fence must reach.
struct MarkdownFence {
    let character: Character
    let length: Int
}
