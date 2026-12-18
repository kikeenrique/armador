//
//  DeveloperConfigFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The developer's `config.toml`, read in the subset of TOML it is written in: `[general]`,
/// `[app.<name>]` / `[app."<name>"]` and `[armador]` headers, `key = "string"` pairs (basic strings with the
/// `\"`, `\\`, `\n`, `\t` escapes), `#` comments and blank lines. Anything else is refused with its line, so
/// the file stays valid TOML and armador needs no TOML dependency. A table or key armador does not read is
/// refused too, a key in a table that does not take it is refused with the table that does, and a table of
/// the earlier template is refused with what replaces it.
public struct DeveloperConfigFile: Equatable, Sendable {
    /// The tables of the earlier template and what replaces each.
    static let retiredTables: [String: String] = [
        "signing": "its `team` is now `team` in `[general]`",
        "copyright": "its `owner` and `notice` are now `copyright_owner` and `copyright_notice` in `[general]`",
        "organization": "it is no longer used; delete it",
        "app_store_connect": "it is no longer used; delete it (the App Store Connect key comes from the "
            + "environment, else Apple's standard key folder)"
    ]

    /// Every value, by table and key; a blank value is kept, and counts as unset where it is read.
    public let values: [DeveloperConfigSection: [DeveloperSetting: String]]

    /// The file `text` holds.
    public init(text: String) throws(DeveloperConfigError) {
        var values: [DeveloperConfigSection: [DeveloperSetting: String]] = [:]
        var section: DeveloperConfigSection?
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let number = index + 1
            let line = raw.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\r")))
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }
            if line.hasPrefix("[") {
                let opened = try Self.section(line, number: number)
                guard values[opened] == nil else {
                    throw .duplicate(line: number, name: opened.description)
                }
                values[opened] = [:]
                section = opened
                continue
            }
            guard let (key, value) = Self.pair(line) else {
                throw .syntax(line: number, text: line)
            }
            guard let section else {
                throw .outsideSection(line: number, key: key)
            }
            guard let setting = DeveloperSetting(rawValue: key) else {
                throw .unknown(line: number, name: "\(section) \(key)")
            }
            switch (setting.isArmadorOnly, section) {
            case (true, .general):
                throw .movedToArmador(line: number, key: key)
            case (true, .app):
                throw .armadorOnly(line: number, key: key, section: section.description)
            case (false, .armador):
                throw .notArmador(line: number, key: key)
            case (true, .armador),
                 (false, .general),
                 (false, .app):
                break
            }
            guard values[section]?[setting] == nil else {
                throw .duplicate(line: number, name: "\(section) \(key)")
            }
            values[section, default: [:]][setting] = value
        }
        self.values = values
    }

    /// Whether `text` is a bare TOML key: ASCII letters, digits, `_` and `-`.
    static func isBareKey(_ text: some StringProtocol) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    /// `text` with the escapes a basic string needs for `"` and `\`.
    static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// The table a header line opens, with an optional trailing comment.
    private static func section(_ line: String, number: Int) throws(DeveloperConfigError) -> DeveloperConfigSection {
        var rest = Substring(line.dropFirst())
        skipSpaces(&rest)
        guard let first = name(&rest) else {
            throw .syntax(line: number, text: line)
        }
        skipSpaces(&rest)
        var appName: String?
        if rest.first == "." {
            rest = rest.dropFirst()
            skipSpaces(&rest)
            guard first.bare, first.text == "app", let second = name(&rest) else {
                throw .syntax(line: number, text: line)
            }
            appName = second.text
            skipSpaces(&rest)
        }
        guard rest.first == "]" else {
            throw .syntax(line: number, text: line)
        }
        let tail = rest.dropFirst().trimmingCharacters(in: .whitespaces)
        guard tail.isEmpty || tail.hasPrefix("#") else {
            throw .syntax(line: number, text: line)
        }
        if let appName {
            return .app(appName)
        }
        if first.text == "general" {
            return .general
        }
        if first.text == "armador" {
            return .armador
        }
        if let replacement = retiredTables[first.text] {
            throw .retired(line: number, table: first.text, replacement: replacement)
        }
        throw .unknown(line: number, name: "[\(first.text)]")
    }

    /// A bare key or a basic string at the start of `text`, consumed; nil when neither is there.
    private static func name(_ text: inout Substring) -> (text: String, bare: Bool)? {
        if text.first == "\"" {
            guard let (value, end) = basicString(text) else {
                return nil
            }
            text = text[end...]
            return (value, false)
        }
        let bare = text.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
        guard !bare.isEmpty else {
            return nil
        }
        text = text.dropFirst(bare.count)
        return (String(bare), true)
    }

    private static func skipSpaces(_ text: inout Substring) {
        text = text.drop { $0 == " " || $0 == "\t" }
    }

    /// The key and decoded value of a `key = "value"` line with an optional trailing comment.
    private static func pair(_ line: String) -> (String, String)? {
        guard let equals = line.firstIndex(of: "=") else {
            return nil
        }
        let key = line[..<equals].trimmingCharacters(in: .whitespaces)
        let rest = Substring(line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces))
        guard isBareKey(key), let (value, end) = basicString(rest) else {
            return nil
        }
        let tail = rest[end...].trimmingCharacters(in: .whitespaces)
        return tail.isEmpty || tail.hasPrefix("#") ? (key, value) : nil
    }

    /// The decoded basic string `text` starts with and the index after its closing quote; nil when `text`
    /// starts with no such string, holds an escape outside the subset or ends before the closing quote.
    private static func basicString(_ text: Substring) -> (String, Substring.Index)? {
        guard text.first == "\"" else {
            return nil
        }
        var value = ""
        var escaped = false
        var index = text.index(after: text.startIndex)
        while index < text.endIndex {
            let character = text[index]
            if escaped {
                switch character {
                case "\"":
                    value.append("\"")
                case "\\":
                    value.append("\\")
                case "n":
                    value.append("\n")
                case "t":
                    value.append("\t")
                default:
                    return nil
                }
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "\"" {
                return (value, text.index(after: index))
            } else {
                value.append(character)
            }
            index = text.index(after: index)
        }
        return nil
    }

    /// The value of `setting` in `section`, trimmed; nil when absent or blank.
    public func value(_ setting: DeveloperSetting, in section: DeveloperConfigSection) -> String? {
        guard let value = values[section]?[setting]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return nil
        }
        return value
    }
}
