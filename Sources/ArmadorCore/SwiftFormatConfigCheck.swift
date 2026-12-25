//
//  SwiftFormatConfigCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The check that an app's own `.swift-format` only adds to the shared format file.
///
/// SwiftFormat reads the shared file first and the app's after it, and the later one wins, an `--enable`
/// over a shared `--disable` included. So the app's file may hold a formatting option the shared file
/// does not set, a further rule under `--enable`, and an `--exclude` that leaves out none of the app's
/// own code.
public enum SwiftFormatConfigCheck {
    /// One option of a format file: its normalized name, its value and the line without its comment.
    private struct Line {
        let name: String
        let value: String
        let text: String
    }

    /// The older spellings SwiftFormat still reads, by the name its option list has now. An option of
    /// the app's under an older name than these is on no list, so it is refused.
    static let currentNames = ["commas": "trailingcommas", "empty": "voidtype"]

    /// The formatting options in what `swiftformat --options` prints, without case or hyphens.
    public static func formattingOptions(in output: String) -> Set<String> {
        Set(output.split(whereSeparator: \.isNewline)
            .filter { $0.hasPrefix("--") }
            .compactMap { $0.split(separator: " ").first }
            .map { normalized(String($0)) })
    }

    /// The differences of the app's file `contents`, named `configName`, from the `shared` file.
    /// `formattingOptions` are the options SwiftFormat has for its rules; `paths` judges `--exclude`.
    public static func differences(contents: String,
                                   configName: String,
                                   shared: String,
                                   formattingOptions: Set<String>,
                                   paths: SourcePathCheck) -> SharedSettingsReport {
        let sharedLines = lines(of: shared)
        let sharedValues = Dictionary(sharedLines.map { ($0.name, $0.value) }) { _, last in last }
        let sharedRules = { (name: String) in
            Set(sharedLines.filter { $0.name == name }.flatMap { list($0.value) }.map { $0.lowercased() })
        }
        let disabled = sharedRules("disable")
        let enabled = sharedRules("enable")
        var report = SharedSettingsReport()
        for line in lines(of: contents) {
            switch line.name {
            case "enable":
                for rule in list(line.value) {
                    if disabled.contains(rule.lowercased()) || enabled.contains(rule.lowercased()) {
                        let sharedOption = disabled.contains(rule.lowercased()) ? "--disable" : "--enable"
                        report.refused.append("\(configName): --enable \(rule), the shared file has " +
                            "\(sharedOption) \(rule) — remove it")
                    } else {
                        report.allowed.append("own formatter rule: \(rule)")
                    }
                }
            case "exclude":
                report.append(paths.report(configName: configName,
                                           included: [],
                                           excluded: list(line.value),
                                           excludedKey: "--exclude"))
            case "disable":
                report.refused.append("\(configName): \(line.text) switches a formatter rule off; the shared file " +
                    "decides which rules run — remove it")
            default:
                if let value = sharedValues[line.name] {
                    report.refused.append("\(configName): \(line.text), the shared value is '\(value)' — remove it")
                } else if formattingOptions.contains(line.name) {
                    report.allowed.append("own formatter option: \(line.text)")
                } else {
                    report.refused.append("\(configName): \(line.text) is not a formatting option " +
                        "`swiftformat --options` lists; the shared file does not set it — remove it")
                }
            }
        }
        return report
    }

    /// An option's name as SwiftFormat compares it: without case or hyphens, an older name as the
    /// current one.
    static func normalized(_ option: String) -> String {
        let name = option.lowercased().filter { $0 != "-" }
        return currentNames[name] ?? name
    }

    /// The options of a format file, one per line; a `#` starts a comment.
    private static func lines(of contents: String) -> [Line] {
        contents.split(whereSeparator: \.isNewline).compactMap { rawLine in
            let text = SwiftLintConfigYAML.trim(String(rawLine.prefix { $0 != "#" }))
            guard !text.isEmpty else {
                return nil
            }
            let parts = text.split(maxSplits: 1, whereSeparator: \.isWhitespace)
            return Line(name: normalized(String(parts[0])),
                        value: parts.count > 1 ? SwiftLintConfigYAML.trim(String(parts[1])) : "",
                        text: text)
        }
    }

    private static func list(_ value: String) -> [String] {
        value.split(separator: ",").map { SwiftLintConfigYAML.trim(String($0)) }.filter { !$0.isEmpty }
    }
}
