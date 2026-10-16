//
//  PresignedURLRedaction.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test --xcodebuild via-tuist` needs Tuist's `--verbose` (``TestInvocation/tuistOptions``), and
//  `--verbose` also prints Tuist's HTTP debug lines — the storage upload responses among them, whose
//  bodies carry presigned S3-style URLs (`X-Amz-Credential`, `X-Amz-Signature`, `X-Amz-Expires=120`). CI
//  publishes the console as the step log and uploads the raw log as an artifact, so those values are
//  redacted in the stream, line by line, before either copy is written (``PresignedURLRedactingFilter``).
//
//  Why redaction and not a filter that keeps only xcodebuild's lines: in Tuist 4.212.0 they cannot be
//  told apart. `XcodeBuildController.run` re-prints each xcodebuild stdout line with `logger.info` and each
//  stderr line with `logger.error`; Tuist's own debug lines are `logger.debug`; and the console handler
//  (`StandardLogHandler`) writes every level below `.error` to stdout, unprefixed. So xcodebuild's stdout
//  and Tuist's debug lines share one stream with no marker, and the HTTP bodies span several lines.
//
//  Only the VALUE of each signature-bearing query parameter is replaced; the line, the URL's host and
//  path, and every other parameter stay, so the log still shows what was uploaded where. Pure: the
//  streaming is the caller's (``PresignedURLRedactingFilter``, `XcodebuildRoute.teeTestLine`).
//

import Foundation

/// Redacts the credential-bearing query parameters of presigned storage URLs in text.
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
