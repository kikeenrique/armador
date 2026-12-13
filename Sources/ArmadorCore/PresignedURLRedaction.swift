//
//  PresignedURLRedaction.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Redacts the credential-bearing query parameters of presigned storage URLs in text.
///
/// Tuist's `--verbose` on the via-tuist test route prints its HTTP debug lines, whose upload responses
/// carry presigned URLs, into the same unprefixed stream as xcodebuild's lines, so they cannot be
/// filtered out and are redacted instead. Only each parameter's value is replaced, so the log still
/// shows what was uploaded where; the streaming is ``PresignedURLRedactingFilter``'s.
/// `specs/build-and-commands.md` § On `armador test`.
public enum PresignedURLRedaction {
    /// The query parameters whose values are replaced, matched case-insensitively: the signature, the
    /// access-key credential scope, and a temporary-credentials session token when one is present.
    public static let parameterNames = ["X-Amz-Signature", "X-Amz-Credential", "X-Amz-Security-Token"]

    /// What a redacted value reads as — Tuist's own spelling for the `Authorization` header it hides.
    public static let placeholder = "[REDACTED]"

    /// `text` with the value of every ``parameterNames`` parameter replaced by ``placeholder``. A value
    /// ends at the next character that cannot be part of a query value in a log line — `&`, a quote,
    /// whitespace, `\` (a JSON escape), `<`, `>`, `,`, `;`, `#`, `)`, `]` or `}`. Text without such a
    /// parameter is returned unchanged, and redacting twice changes nothing more.
    public static func redact(_ text: String) -> String {
        var result = text
        for name in parameterNames {
            let marker = name + "="
            var searchStart = result.startIndex
            while let found = result.range(of: marker, options: .caseInsensitive, range: searchStart ..< result.endIndex) {
                let valueStart = found.upperBound
                // Already redacted (`]` ends a value, so the placeholder would otherwise be re-wrapped).
                if result[valueStart...].hasPrefix(placeholder) {
                    searchStart = result.index(valueStart, offsetBy: placeholder.count)
                    continue
                }
                let valueEnd = result[valueStart...].firstIndex(where: endsValue) ?? result.endIndex
                result.replaceSubrange(valueStart ..< valueEnd, with: placeholder)
                searchStart = result.index(valueStart, offsetBy: placeholder.count)
            }
        }
        return result
    }

    /// Whether `character` ends a query value in a log line.
    static func endsValue(_ character: Character) -> Bool {
        character.isWhitespace || "&\"'\\<>,;#)]}".contains(character)
    }
}
