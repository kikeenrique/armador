//
//  MarkdownDelimiter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A run of `*`, `_` or `~~` in a paragraph — a potential emphasis opener or closer.
struct MarkdownDelimiter {
    let character: Unicode.Scalar
    let start: Int
    /// The run's length as written — the rule of 3 reads this, never what is left.
    let length: Int
    /// The characters not yet used by a match; 0 once used up or removed as literal.
    var remaining: Int
    /// The characters a match actually used; less than `length` leaves the rest unmatched.
    var consumed = 0
    let canOpen: Bool
    let canClose: Bool
}
