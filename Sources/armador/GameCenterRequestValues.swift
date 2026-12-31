//
//  GameCenterRequestValues.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation

/// The attributes of a write as the types the library's requests take. An absent attribute is nil, so the
/// request leaves it out; a value of another type is an error, never dropped.
struct GameCenterRequestValues {
    let attributes: [String: GameCenterValue]

    /// The value `read` finds, of an attribute a request cannot be made without.
    func required<Value>(_ name: String, _ read: (String) throws -> Value?) throws -> Value {
        guard let value = try read(name) else {
            throw GameCenterWriteError.unusableValue(attribute: name, value: "none")
        }
        return value
    }

    func text(_ name: String) throws -> String? {
        try value(name) { value in
            guard case let .text(text) = value else {
                return nil
            }
            return text
        }
    }

    func flag(_ name: String) throws -> Bool? {
        try value(name) { value in
            guard case let .flag(flag) = value else {
                return nil
            }
            return flag
        }
    }

    func integer(_ name: String) throws -> Int? {
        try value(name) { value in
            guard case let .number(number) = value else {
                return nil
            }
            return Int("\(number)")
        }
    }

    /// A number as the text the interface takes it in.
    func numberText(_ name: String) throws -> String? {
        try value(name) { value in
            guard case let .number(number) = value else {
                return nil
            }
            return "\(number)"
        }
    }

    // swiftlint:disable:next discouraged_optional_collection - the library's attribute is optional
    func properties(_ name: String) throws -> [String: String]? {
        try value(name) { value in
            guard case let .properties(properties) = value else {
                return nil
            }
            return properties
        }
    }

    func date(_ name: String) throws -> Date? {
        try value(name) { value in
            guard case let .text(text) = value else {
                return nil
            }
            return ISO8601DateFormatter().date(from: text)
        }
    }

    /// One of the values an enumeration of the interface names.
    func choice<Choice: RawRepresentable<String>>(_ name: String) throws -> Choice? {
        try value(name) { value in
            guard case let .text(text) = value else {
                return nil
            }
            return Choice(rawValue: text)
        }
    }

    private func value<Value>(_ name: String, _ convert: (GameCenterValue) -> Value?) throws -> Value? {
        guard let value = attributes[name], !value.isEmpty else {
            return nil
        }
        guard let converted = convert(value) else {
            throw GameCenterWriteError.unusableValue(attribute: name, value: value.shown)
        }
        return converted
    }
}
