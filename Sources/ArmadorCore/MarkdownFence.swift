//
//  MarkdownFence.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// An open code fence: its character and run length, which the closing fence must reach.
struct MarkdownFence {
    let character: Character
    let length: Int
}
