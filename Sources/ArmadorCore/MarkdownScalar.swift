//
//  MarkdownScalar.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// CommonMark's character classes, as the flanking rules read them.
enum MarkdownScalar {
    /// Whitespace, or no character at all (the paragraph's start or end).
    static func isWhitespace(_ scalar: Unicode.Scalar?) -> Bool {
        guard let scalar else {
            return true
        }
        return scalar.properties.isWhitespace
    }

    /// CommonMark's Unicode punctuation: the P and S general categories.
    static func isPunctuation(_ scalar: Unicode.Scalar?) -> Bool {
        guard let scalar else {
            return false
        }
        switch scalar.properties.generalCategory {
        case .connectorPunctuation,
             .dashPunctuation,
             .openPunctuation,
             .closePunctuation,
             .initialPunctuation,
             .finalPunctuation,
             .otherPunctuation,
             .mathSymbol,
             .currencySymbol,
             .modifierSymbol,
             .otherSymbol:
            return true
        default:
            return false
        }
    }

    /// ASCII punctuation — what a backslash escapes.
    static func isASCIIPunctuation(_ scalar: Unicode.Scalar) -> Bool {
        scalar.isASCII && isPunctuation(scalar)
    }
}
