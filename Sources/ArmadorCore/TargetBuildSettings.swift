//
//  TargetBuildSettings.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One target's block of `xcodebuild -showBuildSettings` output. A scheme's query prints a block for each
/// target it builds, so a value read across blocks could pair one target's folder with another's product.
struct TargetBuildSettings {
    private static let header = "Build settings for action "
    private static let targetMark = " and target "

    /// The target's name; nil for settings printed before any header.
    let target: String?
    private var values: [String: String] = [:]

    /// The blocks of `output`, in order.
    static func parse(_ output: String) -> [TargetBuildSettings] {
        var blocks: [TargetBuildSettings] = []
        var current = TargetBuildSettings(target: nil)
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let name = targetName(inHeader: trimmed) {
                blocks.append(current)
                current = TargetBuildSettings(target: name)
            } else if let separator = trimmed.range(of: " = ") {
                let key = String(trimmed[..<separator.lowerBound])
                if current.values[key] == nil {
                    current.values[key] = String(trimmed[separator.upperBound...])
                }
            }
        }
        return blocks + [current]
    }

    /// The target a block's header line names, without the quotes a name with a space may carry.
    private static func targetName(inHeader line: String) -> String? {
        guard line.hasPrefix(header), line.hasSuffix(":"), let mark = line.range(of: targetMark) else {
            return nil
        }
        return line[mark.upperBound...].dropLast().trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    }

    /// The value of `key`, the first one when the block repeats it.
    subscript(key: String) -> String? {
        values[key]
    }
}
