//
//  SwiftLintConfigFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The rule lists, path lists, custom rule ids, top-level keys and structural errors of one SwiftLint
/// configuration, read line by line rather than through a YAML library.
///
/// The structural errors are a list given an inline value (a path list may have one that fits on its
/// line), an entry that is empty or not a string, a top-level line that is not a key, and a root that is
/// not a mapping.
public struct SwiftLintConfigFile: Sendable {
    /// The top-level keys whose value is a list of rule identifiers.
    public static let ruleListKeys: Set = ["analyzer_rules", "disabled_rules", "only_rules", "opt_in_rules"]

    /// The top-level keys whose value is a list of paths.
    public static let pathListKeys: Set = ["excluded", "included"]

    /// Each rule-list key's entries, in order (every key present, empty when absent).
    public private(set) var ruleLists: [String: [SwiftLintConfigRuleEntry]]
    /// Each path-list key's entries, in order; a key the file does not have is absent.
    public private(set) var pathLists: [String: [String]] = [:]
    /// Every top-level key, in order.
    public private(set) var topLevelKeys: [String] = []
    /// The `custom_rules` ids, in order.
    public private(set) var customRuleIds: [String] = []
    /// The `parent_config` value, unquoted, or `nil` when the key is absent or empty.
    public private(set) var parentConfig: String?
    /// The structural errors, in the order found.
    public private(set) var errors: [String] = []

    private var listPositions: [String: Int]
    private var currentRuleList: String?
    private var currentPathList: String?
    private var insideCustomRules = false
    /// The indent of the first id under `custom_rules`, which every other id shares.
    private var customRuleIndent: Int?

    /// Parses `contents`.
    public init(contents: String) {
        ruleLists = Dictionary(uniqueKeysWithValues: Self.ruleListKeys.map { ($0, [SwiftLintConfigRuleEntry]()) })
        listPositions = Dictionary(uniqueKeysWithValues: Self.ruleListKeys.map { ($0, 0) })
        for rawLine in contents.components(separatedBy: .newlines) {
            read(rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r")))
        }
        if topLevelKeys.isEmpty {
            errors.append("root YAML value must be a dictionary")
        }
    }

    private mutating func read(_ line: String) {
        let trimmedLine = SwiftLintConfigYAML.trim(line)
        if trimmedLine.isEmpty || trimmedLine.hasPrefix("#") || trimmedLine == "---" || trimmedLine == "..." {
            return
        }
        if trimmedLine.hasPrefix("-") {
            if let currentRuleList {
                readRuleListItem(trimmedLine, key: currentRuleList)
            } else if let currentPathList {
                readPath(SwiftLintConfigYAML.trim(String(trimmedLine.dropFirst())), key: currentPathList)
            }
            return
        }
        let indent = SwiftLintConfigYAML.leadingSpaceCount(line)
        if indent == 0 {
            readTopLevelKey(line, trimmedLine: trimmedLine)
        } else if insideCustomRules, indent == customRuleIndent ?? indent, let colon = trimmedLine.firstIndex(of: ":") {
            customRuleIndent = indent
            let customRuleId = SwiftLintConfigYAML.unquotedScalarValue(String(trimmedLine[..<colon]))
            if !customRuleId.isEmpty {
                customRuleIds.append(customRuleId)
            }
        } else if let currentPathList {
            errors.append("\(currentPathList) must be a list of paths, one per line; got '\(trimmedLine)'")
        }
    }

    private mutating func readTopLevelKey(_ line: String, trimmedLine: String) {
        currentRuleList = nil
        currentPathList = nil
        insideCustomRules = false
        guard let colon = line.firstIndex(of: ":") else {
            errors.append("top-level YAML entries must be dictionaries; got '\(trimmedLine)'")
            return
        }
        let key = SwiftLintConfigYAML.unquotedScalarValue(String(line[..<colon]))
        topLevelKeys.append(key)
        let valueAfterColon = SwiftLintConfigYAML.removeInlineComment(from: String(line[line.index(after: colon)...]))
        if Self.ruleListKeys.contains(key) {
            currentRuleList = key
            if !valueAfterColon.isEmpty {
                errors.append("\(key) must be a YAML list of rule identifier strings")
            }
        } else if Self.pathListKeys.contains(key) {
            currentPathList = key
            readInlinePaths(valueAfterColon, key: key)
        } else if key == "parent_config" {
            let value = SwiftLintConfigYAML.unquotedScalarValue(valueAfterColon)
            parentConfig = value.isEmpty ? nil : value
        } else if key == "custom_rules" {
            insideCustomRules = true
            if !valueAfterColon.isEmpty {
                errors.append("custom_rules must be a YAML dictionary when present")
            }
        }
    }

    private mutating func readRuleListItem(_ scalarLine: String, key: String) {
        listPositions[key, default: 0] += 1
        let position = listPositions[key, default: 0]
        let scalar = SwiftLintConfigYAML.trim(String(scalarLine.dropFirst()))
        if scalar.isEmpty {
            errors.append("\(key)[\(position)] must not be empty")
        } else if SwiftLintConfigYAML.isStringScalar(scalar) {
            ruleLists[key, default: []].append(SwiftLintConfigRuleEntry(rule: SwiftLintConfigYAML.unquotedScalarValue(scalar),
                                                                        position: position))
        } else {
            errors.append("\(key)[\(position)] must be a rule identifier string, got " +
                "'\(SwiftLintConfigYAML.removeInlineComment(from: scalar))'")
        }
    }

    /// The value on a path list's own line: nothing, one path, or a list between brackets.
    private mutating func readInlinePaths(_ value: String, key: String) {
        if value.hasPrefix("[") {
            if SwiftLintConfigYAML.isFlowList(value) {
                pathLists[key, default: []] += SwiftLintConfigYAML.flowList(value)
            } else {
                errors.append("\(key) must be a list of paths, one per line; got '\(value)'")
            }
        } else if !value.isEmpty {
            readPath(value, key: key)
        }
    }

    private mutating func readPath(_ scalar: String, key: String) {
        let path = SwiftLintConfigYAML.unquotedScalarValue(scalar)
        // An unquoted `*` or `&` starts a YAML alias or anchor, whose value is elsewhere in the file.
        if path.isEmpty || !SwiftLintConfigYAML.isStringScalar(scalar) || "*&!|>".contains(scalar.prefix(1)) {
            errors.append("\(key) must be a list of paths, one per line; got '\(scalar)'")
        } else {
            pathLists[key, default: []].append(path)
        }
    }
}
