//
//  CodeStyleHeaderFormatter.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// Formats one Swift file's module-aware header from the file's text alone.
///
/// The match of an old Xcode-style header is narrow on purpose: only its metadata lines are
/// replaced, so a note below the header survives as a source comment. See
/// `specs/build-and-commands.md` § Style, docs, housekeeping (the header check).
public struct CodeStyleHeaderFormatter: Sendable {
    /// The year a file without a dated header gets.
    public let currentYear: Int
    /// The owner and notice the copyright line carries, from the app's configuration.
    public let copyright: CodeStyleCopyright

    public init(currentYear: Int, copyright: CodeStyleCopyright) {
        self.currentYear = currentYear
        self.copyright = copyright
    }

    /// The module a repository-relative path belongs to: `<modulesDirectory>/<Module>/…` (`Tools` for
    /// `<modulesDirectory>/tools/…`), `Scripts`, `Manifests` for the Tuist manifests, else the app's name.
    public static func moduleName(relativePath: String,
                                  appName: String = AppIdentity.name,
                                  modulesDirectory: String = ModulesLocation.directory) -> String {
        let components = relativePath.split(separator: "/").map(String.init)
        if let module = ModulesLocation.moduleRelativeComponents(parts: components, modulesDirectory: modulesDirectory)?
            .first {
            return module == "tools" ? "Tools" : module
        }
        if components.first == "scripts" {
            return "Scripts"
        }
        if components.first == "Tuist" || components.first == "Project.swift" || components.first == "Tuist.swift" {
            return "Manifests"
        }
        return appName
    }

    /// Whether the line is a SwiftLint disable or enable directive, which stays above the header.
    static func isLeadingSwiftLintDirective(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("// swiftlint:disable") || trimmed.hasPrefix("// swiftlint:enable")
    }

    /// `contents` with the module-aware header for the file at `relativePath`.
    public func formattedContents(relativePath: String, contents originalContents: String) -> String {
        let contents = originalContents.replacingOccurrences(of: "\r\n", with: "\n")
        let fileName = relativePath.split(separator: "/").last.map(String.init) ?? relativePath
        var lines = contents.components(separatedBy: "\n")
        if contents.hasSuffix("\n") {
            lines.removeLast()
        }

        let prefix = leadingPrefix(in: lines)
        var remainingLines = Array(lines.dropFirst(stackedXcodeHeadersEnd(in: lines, start: prefix.bodyStart)))
        while remainingLines.first?.isEmpty == true {
            remainingLines.removeFirst()
        }

        let headerLines = [
            "//",
            "//  \(fileName)",
            "//  \(Self.moduleName(relativePath: relativePath))",
            "//",
            copyright.line(year: headerYear(in: contents)),
            "//"
        ]

        var outputLines = prefix.lines
        if !outputLines.isEmpty {
            outputLines.append("")
        }
        outputLines += headerLines
        outputLines.append("")
        outputLines += remainingLines
        return outputLines.joined(separator: "\n") + "\n"
    }

    func leadingPrefix(in lines: [String]) -> CodeStyleHeaderPrefix {
        var prefix: [String] = []
        var searchStart = 0

        if lines.first?.hasPrefix("#!") == true {
            prefix.append(lines[0])
            searchStart = 1
            while searchStart < lines.count, lines[searchStart].isEmpty {
                searchStart += 1
            }
        }

        while searchStart < lines.count, Self.isLeadingSwiftLintDirective(lines[searchStart]) {
            prefix.append(lines[searchStart])
            searchStart += 1
            while searchStart < lines.count, lines[searchStart].isEmpty {
                searchStart += 1
            }
        }

        return CodeStyleHeaderPrefix(lines: prefix, bodyStart: searchStart)
    }

    func stackedXcodeHeadersEnd(in lines: [String], start: Int) -> Int {
        var headerStart = start
        var bodyStart = start
        while let headerEnd = xcodeHeaderEnd(in: lines, start: headerStart) {
            bodyStart = headerEnd
            headerStart = headerEnd
            while headerStart < lines.count, lines[headerStart].isEmpty {
                headerStart += 1
            }
        }
        return bodyStart
    }

    func xcodeHeaderEnd(in lines: [String], start: Int) -> Int? {
        guard start + 3 < lines.count else {
            return nil
        }
        let headerPrefix = lines[start ..< start + 4].map { $0.trimmingCharacters(in: .whitespaces) }
        guard headerPrefix[0] == "//",
              headerPrefix[1].hasPrefix("//  "),
              headerPrefix[1].hasSuffix(".swift"),
              headerPrefix[2].hasPrefix("//  "),
              headerPrefix[3] == "//" else {
            return nil
        }

        let metadataStart = start + 4
        guard metadataStart < lines.count else {
            return metadataStart
        }
        let metadataLine = lines[metadataStart].trimmingCharacters(in: .whitespaces)
        guard metadataLine.hasPrefix("//  Created by ") || metadataLine.hasPrefix("//  Copyright ") else {
            return metadataStart
        }
        let metadataEnd = metadataStart + 1
        if metadataEnd < lines.count, lines[metadataEnd].trimmingCharacters(in: .whitespaces) == "//" {
            return metadataEnd + 1
        }
        return metadataEnd
    }
}
