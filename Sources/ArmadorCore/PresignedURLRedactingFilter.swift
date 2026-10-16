//
//  PresignedURLRedactingFilter.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  ``PresignedURLRedaction`` as a streaming line filter: `armador test --xcodebuild via-tuist` runs its test
//  line through it (`XcodebuildRoute.teeTestLine`), between the producer and `tee`, so the live console copy
//  — on CI, the published step log — and the saved raw log both carry Tuist's presigned storage URLs with
//  their signature, credential and token values redacted. It admits every line; only a line the redaction
//  changes is rewritten, so every other line, a blank one included, reaches `tee` byte for byte.
//
//  Line by line gives the same text as redacting the whole log at once: a redacted value ends at
//  whitespace, so never past its line's terminator.
//

import ReleaseCore

/// Admits every line, and forwards a line carrying a presigned URL with ``PresignedURLRedaction`` applied.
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
