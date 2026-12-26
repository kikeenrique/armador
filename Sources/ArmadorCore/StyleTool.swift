//
//  StyleTool.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The two tools the style commands run, each with the one version armador's shared settings are written
/// for, and the check of the copy on `PATH` against it.
///
/// The match is exact: two patch releases of SwiftFormat format the same file differently under the same
/// settings, so a floor or a shared minor version would not hold two checkouts to one result.
public enum StyleTool: String, CaseIterable, Sendable {
    case swiftFormat = "swiftformat"
    case swiftLint = "swiftlint"

    /// What the copy of a tool on `PATH` answered when asked for its version.
    public enum Answer: Equatable, Sendable {
        /// No executable of that name is on `PATH`.
        case notOnPath
        /// The copy at `path` failed, or printed no version.
        case noVersion(path: String)
        /// The copy at `path` printed `version`.
        case version(String, path: String)
    }

    /// The version an app pins. A bump moves armador's own `mise.toml` in the same change, which a unit
    /// test holds to these.
    public var version: String {
        switch self {
        case .swiftFormat:
            "0.64.8"
        case .swiftLint:
            "0.65.1"
        }
    }

    /// The tool's own name, for a message.
    public var name: String {
        switch self {
        case .swiftFormat:
            "SwiftFormat"
        case .swiftLint:
            "SwiftLint"
        }
    }

    /// The arguments that make the tool print its version.
    public var versionArguments: [String] {
        switch self {
        case .swiftFormat:
            ["--version"]
        case .swiftLint:
            ["version"]
        }
    }

    /// The line of `mise.toml` `[tools]` that pins the tool.
    public var pinLine: String {
        "\(rawValue) = \"\(version)\""
    }

    /// The version in what a tool printed: the first line that starts with a digit, trimmed; nil when no
    /// line does.
    public static func version(fromOutput output: String) -> String? {
        output.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { $0.first?.isNumber == true }
    }

    /// The failure for `answer`, nil when the copy that answered is the named version.
    ///
    /// It names the copy's path, since a shell without mise's `PATH` can find another copy than the one
    /// the app pins.
    public func failure(for answer: Answer) -> ToolchainPinCheck.Failure? {
        let found: String
        switch answer {
        case .notOnPath:
            found = "\(rawValue) is not on PATH"
        case let .noVersion(path):
            found = "\(rawValue) on PATH (\(path)) printed no version"
        case let .version(version, path):
            guard version != self.version else {
                return nil
            }
            found = "\(rawValue) on PATH (\(path)) is \(version)"
        }
        return ToolchainPinCheck.Failure(
            subject: "\(name) version",
            message: "\(found); armador's shared settings need exactly \(version). "
                + "Write `\(pinLine)` under [tools] in mise.toml and run `mise install`."
        )
    }
}
