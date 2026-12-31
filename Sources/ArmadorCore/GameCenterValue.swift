//
//  GameCenterValue.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One attribute of a Game Center entry or localization, as the resources file or App Store Connect holds
/// it, in a form the two can be compared in.
public enum GameCenterValue: Equatable, Sendable {
    case text(String)
    case number(Decimal)
    case flag(Bool)
    case properties([String: String])
    case none

    /// The kind of value an attribute holds.
    public enum Shape: Sendable {
        case text, number, flag, properties, date
    }

    private static let shownLength = 60

    /// Whether the value holds nothing: App Store Connect leaves out what the file writes as an empty text,
    /// an empty object or a null.
    public var isEmpty: Bool {
        switch self {
        case let .text(text):
            text.isEmpty
        case let .properties(properties):
            properties.isEmpty
        case .none:
            true
        case .number,
             .flag:
            false
        }
    }

    /// The value as a report line shows it, a long text cut.
    public var shown: String {
        guard !isEmpty else {
            return "none"
        }
        switch self {
        case let .text(text):
            let line = text.replacingOccurrences(of: "\n", with: " ")
            return "\"\(line.count > Self.shownLength ? line.prefix(Self.shownLength - 1) + "…" : line)\""
        case let .number(number):
            return "\(number)"
        case let .flag(flag):
            return "\(flag)"
        case let .properties(properties):
            return "{" + properties.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ") + "}"
        case .none:
            return "none"
        }
    }

    /// Whether the two hold the same: every empty value equals every other.
    public func matches(_ other: Self) -> Bool {
        self == other || (isEmpty && other.isEmpty)
    }

    /// The value read for an attribute of `shape`. The file and App Store Connect may write one number or
    /// one moment differently, so both sides pass through here; a text that does not read as the shape
    /// stays a text.
    public func normalized(as shape: Shape) -> Self {
        guard case let .text(text) = self, !text.isEmpty else {
            return self
        }
        switch shape {
        case .number:
            // `Decimal(string:)` reads the digits a text starts with and drops the rest.
            guard text.allSatisfy({ $0.isNumber || "+-.".contains($0) }), let number = Decimal(string: text) else {
                return self
            }
            return .number(number)
        case .date:
            return Self.moment(text).map(Self.date) ?? self
        case .text,
             .flag,
             .properties:
            return self
        }
    }
}

extension GameCenterValue {
    /// A moment as the text both sides are compared in.
    public static func date(_ date: Date) -> Self {
        .text(ISO8601DateFormatter().string(from: date))
    }

    private static func moment(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: text) {
            return date
        }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text)
    }
}

extension GameCenterValue {
    /// The value a JSON document holds.
    init(json: TuistJSONValue) {
        switch json {
        case let .string(text):
            self = .text(text)
        case let .number(number):
            self = .number(Decimal(number))
        case let .bool(flag):
            self = .flag(flag)
        case let .object(fields):
            self = .properties(fields.mapValues(\.summary))
        case .array:
            self = .text(json.summary)
        case .null:
            self = .none
        }
    }
}

extension GameCenterValue {
    /// Whether the value is of `shape`, once ``normalized(as:)`` has read it.
    func has(shape: Shape) -> Bool {
        switch (self, shape) {
        case let (.text(text), .date):
            Self.moment(text) != nil
        case (.text, .text),
             (.number, .number),
             (.flag, .flag),
             (.properties, .properties),
             (.none, _):
            true
        case (.text, _),
             (.number, _),
             (.flag, _),
             (.properties, _):
            false
        }
    }
}
