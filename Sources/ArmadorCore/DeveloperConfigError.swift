//
//  DeveloperConfigError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// Why the developer's `config.toml` cannot be read. Each message names the file's line.
public enum DeveloperConfigError: Error, Equatable, Sendable {
    /// A line that is no table header, `key = "string"` pair, comment or blank line.
    case syntax(line: Int, text: String)
    /// A key given twice in one table, or a table opened twice.
    case duplicate(line: Int, name: String)
    /// A table or key armador does not read: a typo would otherwise be ignored silently.
    case unknown(line: Int, name: String)
    /// A pair before the first table header.
    case outsideSection(line: Int, key: String)
    /// A key that belongs in `[general]` only, given in an app's table.
    case generalOnly(line: Int, key: String, section: String)
    /// A table of the earlier template, with what replaces it.
    case retired(line: Int, table: String, replacement: String)

    /// The message, naming the line.
    public func message(file: String) -> String {
        switch self {
        case let .syntax(line, text):
            "\(file):\(line): not a `[general]` or `[app.<name>]` header, `key = \"string\"`, comment or blank "
                + "line: \(text)"
        case let .duplicate(line, name):
            "\(file):\(line): `\(name)` is given twice"
        case let .unknown(line, name):
            "\(file):\(line): `\(name)` is not a setting armador reads; the tables are `[general]` and "
                + "`[app.<name>]`, the keys \(DeveloperSetting.allCases.map { "`\($0.key)`" }.joined(separator: ", "))"
        case let .outsideSection(line, key):
            "\(file):\(line): `\(key)` is outside any table: put it under `[general]` or `[app.<name>]`"
        case let .generalOnly(line, key, section):
            "\(file):\(line): `\(key)` belongs in `[general]` only, not in `\(section)`: it serves armador's own "
                + "release, not an app"
        case let .retired(line, table, replacement):
            "\(file):\(line): `[\(table)]` is a table of the earlier template: \(replacement)"
        }
    }
}
