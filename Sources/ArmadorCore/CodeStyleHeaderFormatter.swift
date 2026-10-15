//
//  CodeStyleHeaderFormatter.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The module-aware Swift file header `code-style-headers` writes:
//
//      //
//      //  <FileName>.swift
//      //  <Module>
//      //
//      //  Copyright © <year> Enrique Garcia Alvarez. All rights reserved.
//      //
//
//  formatted from the file's text alone. A `#!` line and leading SwiftLint disable / enable
//  directives stay above it; every stacked Xcode-style header below them is replaced (the match is
//  intentionally narrow: only the initial Xcode metadata lines go, and notes below the file/module
//  header are kept as source comments). The year is the old header's copyright year, else its
//  "Created by … on d/m/yy" year, else the current one. CRLF becomes LF, and the file ends in one LF.
//

import Foundation

/// Formats one Swift file's header.
public struct CodeStyleHeaderFormatter: Sendable {
    /// The copyright holder.
    public static let owner = "Enrique Garcia Alvarez"

    /// The year a file without a dated header gets.
    public let currentYear: Int

    public init(currentYear: Int) {
        self.currentYear = currentYear
    }

    /// The module a repository-relative path belongs to: `Projects/<Module>/…` (`Tools` for
    /// `Projects/tools/…`), `Scripts`, `Manifests` for the Tuist manifests, else `ExampleApp`.
    public static func moduleName(relativePath: String) -> String {
        let components = relativePath.split(separator: "/").map(String.init)
        if components.first == "Projects", components.count > 1 {
            return components[1] == "tools" ? "Tools" : components[1]
        }
        if components.first == "scripts" {
            return "Scripts"
        }
        if components.first == "Tuist" || components.first == "Project.swift" || components.first == "Tuist.swift" {
            return "Manifests"
        }
        return "ExampleApp"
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
            "//  Copyright \u{00A9} \(headerYear(in: contents)) \(Self.owner). All rights reserved.",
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
