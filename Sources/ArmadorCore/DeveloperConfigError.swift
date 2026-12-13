//
//  DeveloperConfigError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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
    /// A release key in `[general]`, where the previous version kept it: it now belongs in `[armador]`.
    case movedToArmador(line: Int, key: String)
    /// A release key, which belongs in `[armador]` only, given in an app's table.
    case armadorOnly(line: Int, key: String, section: String)
    /// A key for the apps, which belongs in `[general]` or `[app.<name>]`, given in `[armador]`.
    case notArmador(line: Int, key: String)
    /// A table of the earlier template, with what replaces it.
    case retired(line: Int, table: String, replacement: String)

    /// The message, naming the line.
    public func message(file: String) -> String {
        switch self {
        case let .syntax(line, text):
            "\(file):\(line): not a `[general]`, `[app.<name>]` or `[armador]` header, `key = \"string\"`, "
                + "comment or blank line: \(text)"
        case let .duplicate(line, name):
            "\(file):\(line): `\(name)` is given twice"
        case let .unknown(line, name):
            "\(file):\(line): `\(name)` is not a setting armador reads; the tables are `[general]`, "
                + "`[app.<name>]` and `[armador]`, the keys "
                + DeveloperSetting.allCases.map { "`\($0.key)`" }.joined(separator: ", ")
        case let .outsideSection(line, key):
            "\(file):\(line): `\(key)` is outside any table: put it under `[general]`, `[app.<name>]` or "
                + "`[armador]`"
        case let .movedToArmador(line, key):
            "\(file):\(line): `\(key)` is in `[general]`, where the previous version kept it; it now belongs in "
                + "`[armador]`, since it serves armador's own release, not an app: move the line under an "
                + "`[armador]` header"
        case let .armadorOnly(line, key, section):
            "\(file):\(line): `\(key)` belongs in `[armador]` only, not in `\(section)`: it serves armador's own "
                + "release, not an app"
        case let .notArmador(line, key):
            "\(file):\(line): `\(key)` does not belong in `[armador]`, which holds armador's own release values "
                + "only: put it in `[general]`, or in `[app.<name>]` for one app"
        case let .retired(line, table, replacement):
            "\(file):\(line): `[\(table)]` is a table of the earlier template: \(replacement)"
        }
    }
}
