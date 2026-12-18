//
//  TuistJSONValue.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Any JSON value of a `tuist dump` document, for the few fields whose shape is an encoded Swift enum
/// (`{"exact": {"_0": "16.0"}}`) that changes between Tuist versions: decoding it never fails, and
/// ``summary`` renders it as one line.
indirect public enum TuistJSONValue: Decodable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([TuistJSONValue])
    case object([String: TuistJSONValue])
    case null

    /// One line for the value: an enum case with no payload is its name (`all`), a case with one is
    /// `name payload` (`exact 16.0`), positional `_0` wrappers are dropped and a list joins with `, `.
    public var summary: String {
        switch self {
        case let .string(value):
            return value
        case let .number(value):
            return value == value.rounded() ? String(Int(value)) : String(value)
        case let .bool(value):
            return String(value)
        case let .array(values):
            return values.map(\.summary).joined(separator: ", ")
        case .null:
            return ""
        case let .object(fields):
            return fields.keys
                .sorted()
                .map { key in
                    let inner = fields[key]?.summary ?? ""
                    if key.hasPrefix("_") {
                        return inner
                    }
                    return inner.isEmpty ? key : key + " " + inner
                }
                .joined(separator: " ")
        }
    }

    /// The single string inside the value (`{"string": {"_0": "text"}}` → `text`), else nil.
    public var singleString: String? {
        switch self {
        case let .string(value):
            return value
        case let .object(fields) where fields.count == 1:
            return fields.values.first?.singleString
        case let .array(values) where values.count == 1:
            return values.first?.singleString
        case .object,
             .array,
             .number,
             .bool,
             .null:
            return nil
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([TuistJSONValue].self) {
            self = .array(value)
        } else {
            self = try .object(container.decode([String: TuistJSONValue].self))
        }
    }
}
