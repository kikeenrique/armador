//
//  DeveloperConfigError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// Why the developer's `config.toml` cannot be read. Each message names the file's line.
public enum DeveloperConfigError: Error, Equatable, Sendable {
    /// A line that is no `[table]` header, `key = "string"` pair, comment or blank line.
    case syntax(line: Int, text: String)
    /// A key given twice in one table, or a table opened twice.
    case duplicate(line: Int, name: String)
    /// A table or key armador does not read: a typo would otherwise be ignored silently.
    case unknown(line: Int, name: String)

    /// The message, naming the line.
    public func message(file: String) -> String {
        switch self {
        case let .syntax(line, text):
            "\(file):\(line): not a `[table]`, `key = \"string\"`, comment or blank line: \(text)"
        case let .duplicate(line, name):
            "\(file):\(line): `\(name)` is given twice"
        case let .unknown(line, name):
            "\(file):\(line): `\(name)` is not a setting armador reads (see `DeveloperConfig.keys`)"
        }
    }
}
