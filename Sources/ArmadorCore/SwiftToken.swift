//
//  SwiftToken.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One token of Swift source as `SwiftTokenizer` reads it: enough to find calls and type names,
/// not a Swift grammar.
public enum SwiftToken: Equatable, Sendable {
    /// A name or keyword (`Shell`, `let`, `run`), or a number.
    case identifier(String)
    /// A string literal's text. `interpolated` is true when it holds a `\(…)`; the interpolation's own
    /// tokens follow the string token.
    case string(String, interpolated: Bool)
    /// Any other single character (`(`, `.`, `:`, `[`).
    case punctuation(Character)

    /// The name, when this is an identifier.
    public var identifier: String? {
        if case let .identifier(name) = self {
            return name
        }
        return nil
    }

    /// The text, when this is a string literal with no interpolation.
    public var literal: String? {
        if case let .string(text, interpolated) = self, !interpolated {
            return text
        }
        return nil
    }

    /// The token as source-like text, for naming an expression in a message.
    public var text: String {
        switch self {
        case let .identifier(name):
            name
        case let .string(text, _):
            "\"\(text)\""
        case let .punctuation(char):
            String(char)
        }
    }
}
