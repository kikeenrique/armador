//
//  DeveloperConfigFile.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The subset of TOML the developer's `config.toml` is written in: `[table]` headers, `key = "string"`
/// pairs (basic strings with the `\"`, `\\`, `\n`, `\t` escapes), `#` comments and blank lines. Anything
/// else is refused with the line, so the file stays valid TOML and armador needs no TOML dependency.
public struct DeveloperConfigFile: Equatable, Sendable {
    /// One `key = "value"` pair and the line it is on.
    public struct Entry: Equatable, Sendable {
        public let table: String
        public let key: String
        public let value: String
        public let line: Int
    }

    /// Every pair, in file order; a pair before any header has the empty table.
    public let entries: [Entry]

    /// The file `text` holds.
    public init(text: String) throws(DeveloperConfigError) {
        var entries: [Entry] = []
        var table = ""
        var tables: Set<String> = []
        var keys: Set<String> = []
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let number = index + 1
            let line = raw.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\r")))
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }
            if line.hasPrefix("[") {
                guard let name = Self.header(line) else {
                    throw .syntax(line: number, text: line)
                }
                guard tables.insert(name).inserted else {
                    throw .duplicate(line: number, name: "[\(name)]")
                }
                table = name
                continue
            }
            guard let (key, value) = Self.pair(line) else {
                throw .syntax(line: number, text: line)
            }
            let qualified = table.isEmpty ? key : table + "." + key
            guard keys.insert(qualified).inserted else {
                throw .duplicate(line: number, name: qualified)
            }
            entries.append(Entry(table: table, key: key, value: value, line: number))
        }
        self.entries = entries
    }

    /// The value of `key` in `table`, nil when absent.
    public func value(_ table: String, _ key: String) -> String? {
        entries.first { $0.table == table && $0.key == key }?.value
    }

    private static func isBareKey(_ text: some StringProtocol) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    /// The name of a `[name]` header with an optional trailing comment; nil for anything else.
    private static func header(_ line: String) -> String? {
        guard let close = line.firstIndex(of: "]") else {
            return nil
        }
        let name = line[line.index(after: line.startIndex)..<close].trimmingCharacters(in: .whitespaces)
        let rest = line[line.index(after: close)...].trimmingCharacters(in: .whitespaces)
        guard isBareKey(name), rest.isEmpty || rest.hasPrefix("#") else {
            return nil
        }
        return name
    }

    /// The key and decoded value of a `key = "value"` line with an optional trailing comment.
    private static func pair(_ line: String) -> (String, String)? {
        guard let equals = line.firstIndex(of: "=") else {
            return nil
        }
        let key = line[..<equals].trimmingCharacters(in: .whitespaces)
        let rest = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
        guard isBareKey(key), rest.first == "\"" else {
            return nil
        }
        var value = ""
        var escaped = false
        var index = rest.index(after: rest.startIndex)
        while index < rest.endIndex {
            let character = rest[index]
            if escaped {
                switch character {
                case "\"": value.append("\"")
                case "\\": value.append("\\")
                case "n": value.append("\n")
                case "t": value.append("\t")
                default: return nil
                }
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "\"" {
                let tail = rest[rest.index(after: index)...].trimmingCharacters(in: .whitespaces)
                return tail.isEmpty || tail.hasPrefix("#") ? (key, value) : nil
            } else {
                value.append(character)
            }
            index = rest.index(after: index)
        }
        return nil
    }
}
