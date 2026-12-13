//
//  PresignedURLRedactingFilter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Admits every line, and forwards a line carrying a presigned URL with ``PresignedURLRedaction`` applied.
///
/// The via-tuist test line runs through it between the producer and `tee`, so the console copy and
/// the saved raw log are both redacted; every other line reaches `tee` byte for byte. Line by line is
/// enough because a redacted value ends at whitespace, never past its line.
public struct PresignedURLRedactingFilter: ShellLineFilter, Equatable {
    public init() {
    }

    /// Every line passes: this filter redacts, it never drops.
    public mutating func admits(_: String) -> Bool {
        true
    }

    /// `line` redacted, or `nil` when the redaction leaves it unchanged (its bytes then pass as written).
    public func replacement(for line: String) -> String? {
        let redacted = PresignedURLRedaction.redact(line)
        return redacted == line ? nil : redacted
    }
}
