//
//  StyleToolTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("The SwiftFormat and SwiftLint versions armador names")
struct StyleToolTests {
    /// The file at `path` below the package root, climbed from this file: `…/Tests/ArmadorCoreTests/<this>`.
    private static func text(of path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // the package root
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("armador's own mise.toml pins each tool at the named version, once", arguments: StyleTool.allCases)
    func ownPins(tool: StyleTool) throws {
        // Given: the tool pins of this tree's mise.toml.
        let pins = try DependencyReport.miseToolPins(fromTOML: Self.text(of: "mise.toml"))

        // When: those of the tool are read.
        let versions = pins.filter { $0.name == tool.rawValue }.map(\.version)

        // Then: there is one, at the version `machine` asks an app for.
        #expect(versions == [tool.version], "a bump moves StyleTool.version and mise.toml together")
    }

    @Test("the conventions page shows each tool's pin line at the named version, once", arguments: StyleTool.allCases)
    func conventionsPagePins(tool: StyleTool) throws {
        // Given: the page an app reads its pins from.
        let page = try Self.text(of: "documentation/reference/app-conventions.md")

        // When: every pin line of the tool on it is read.
        let lines = try page.matches(of: Regex("`(\(tool.rawValue) = \"[^\"]*\")`", as: (Substring, Substring).self))
            .map { String($0.1) }

        // Then: there is one, and it is the line `machine` tells an app to write.
        #expect(lines == [tool.pinLine], "the pin line in documentation/reference/app-conventions.md")
    }

    @Test("the version is the first line that starts with a digit")
    func versionFromOutput() {
        // Given / When / Then: what the tools print, a notice around it, and no version at all.
        #expect(StyleTool.version(fromOutput: "0.64.8\n") == "0.64.8")
        #expect(StyleTool.version(fromOutput: "warning: a notice\n 0.65.1 \nmore\n") == "0.65.1")
        #expect(StyleTool.version(fromOutput: "command not found") == nil)
        #expect(StyleTool.version(fromOutput: "") == nil)
    }

    @Test("the named version passes", arguments: StyleTool.allCases)
    func match(tool: StyleTool) {
        // Given / When / Then: a copy at the named version has nothing to report.
        #expect(tool.failure(for: .version(tool.version, path: "/bin/\(tool.rawValue)")) == nil)
    }

    @Test("another version of either tool fails, a patch release and a later one included", arguments: [
        (StyleTool.swiftFormat, "0.64.3"), (.swiftFormat, "0.64.9"), (.swiftFormat, "0.65.0"), (.swiftFormat, "0.64"),
        (.swiftLint, "0.65.0"), (.swiftLint, "0.66.0")
    ])
    func mismatch(tool: StyleTool, found: String) throws {
        // Given / When: a copy at another version than the named one.
        let failure = try #require(tool.failure(for: .version(found, path: "/bin/\(tool.rawValue)")))

        // Then: one line names the version found and where, the one wanted and the line to write.
        #expect(failure.line == "✗ \(tool.name) version: \(tool.rawValue) on PATH (/bin/\(tool.rawValue)) is \(found); "
            + "armador's shared settings need exactly \(tool.version). "
            + "Write `\(tool.rawValue) = \"\(tool.version)\"` under [tools] in mise.toml and run `mise install`.")
    }

    @Test("a missing tool, and one that prints no version, each have a line of their own")
    func missingAndSilent() throws {
        // Given / When: no SwiftLint on PATH, and a SwiftFormat that answers nothing.
        let missing = try #require(StyleTool.swiftLint.failure(for: .notOnPath))
        let silent = try #require(StyleTool.swiftFormat.failure(for: .noVersion(path: "/bin/swiftformat")))

        // Then: neither passes, and each says what was seen and the line to write.
        #expect(missing.line.hasPrefix("✗ SwiftLint version: swiftlint is not on PATH; "))
        #expect(missing.line.contains("`\(StyleTool.swiftLint.pinLine)` under [tools] in mise.toml"))
        #expect(silent.line.hasPrefix("✗ SwiftFormat version: swiftformat on PATH (/bin/swiftformat) printed no version; "))
        #expect(silent.line.contains("`\(StyleTool.swiftFormat.pinLine)` under [tools] in mise.toml"))
    }
}
