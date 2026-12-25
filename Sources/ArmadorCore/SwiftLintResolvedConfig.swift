//
//  SwiftLintResolvedConfig.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Every rule's options as SwiftLint applies them, read from `swiftlint rules --config-only`: the
/// defaults, the parent's blocks and the config's own already merged by SwiftLint itself, so a
/// shorthand or an option a block drops shows as the value in force.
public struct SwiftLintResolvedConfig: Equatable, Sendable {
    /// Each rule's options by name, a nested one joined with a dot (`max_length.warning`).
    public let options: [String: [String: String]]

    /// Reads the output of `swiftlint rules --config-only`.
    public init(output: String) {
        var options: [String: [String: String]] = [:]
        var rule = ""
        var parent = ""
        for line in output.split(whereSeparator: \.isNewline).map(String.init) {
            guard let colon = line.firstIndex(of: ":") else {
                continue
            }
            let indent = SwiftLintConfigYAML.leadingSpaceCount(line)
            let key = SwiftLintConfigYAML.trim(String(line[..<colon]))
            let value = SwiftLintConfigYAML.trim(String(line[line.index(after: colon)...]))
            if indent == 0 {
                rule = key
                parent = ""
                options[rule] = options[rule] ?? [:]
            } else if value.isEmpty {
                parent = key
            } else if indent > 2 {
                options[rule, default: [:]]["\(parent).\(key)"] = value
            } else {
                options[rule, default: [:]][key] = value
            }
        }
        self.options = options
    }
}
