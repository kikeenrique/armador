//
//  EnvironmentReferenceTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// Keeps `documentation/reference/environment.md` complete and current: every environment variable
/// armador's Swift sources name is on the page, and every variable the page says those sources read is
/// still named by one.
///
/// A behavioural test cannot see a page fall behind the code, so this suite reads the sources and the
/// page through `#filePath`, as `RetiredEnvironmentKnobTests` does.
///
/// **How a name is recognised in a source.** Either shape counts:
/// 1. a string literal that is all capitals, digits and underscores, starts with a letter and holds at
///    least one underscore (`"ASC_KEY_ID"`); a trailing underscore makes it a prefix (`"SIM_DEVICE_"`);
/// 2. any literal subscripted straight from an environment dictionary (`environment["PATH"]`), which
///    catches a name without an underscore.
///
/// Rule 1 sees only a whole literal, so `"DEVELOPMENT_TEAM=\(team)"` (a build setting on an xcodebuild
/// command line) and `"BUILT_PRODUCTS_DIR = "` (a line prefix in `-showBuildSettings` output) do not
/// match. A name without an underscore that is read through a helper rather than a subscript is the one
/// shape it misses.
///
/// **How the page is read.** Every table row before the heading *Outside armador's Swift sources* names
/// one variable in its first backtick span. A span holding `<` is a family (`SIM_DEVICE_<platform>`): the
/// text before `<` is its prefix. Rows after that heading are variables no Swift source names, so this
/// suite ignores them.
@Suite("The environment reference lists every variable armador names")
struct EnvironmentReferenceTests {
    /// Literals that match rule 1 but are not environment variables, each with the reason. A build
    /// setting, a plist key or an output marker that comes to match goes here, so the rule stays honest
    /// instead of the page growing a false row.
    private static let notEnvironmentVariables: [String: String] = [
        "AWAITING_UPLOAD": "a state App Store Connect gives a picture (GameCenterPicture)",
        "BUILD_DIR": "a build setting `armador build` refuses after `--` (BuildSettingArguments)",
        "BUILD_ROOT": "a build setting `armador build` refuses after `--` (BuildSettingArguments)",
        "BUILT_PRODUCTS_DIR": "a build setting read from `-showBuildSettings` output (AppLocator)",
        "CONFIGURATION_BUILD_DIR": "a build setting `armador build` refuses after `--` (BuildSettingArguments)",
        "FULL_PRODUCT_NAME": "a build setting read from `-showBuildSettings` output (AppLocator)",
        "PREPARE_FOR_SUBMISSION": "a state App Store Connect gives a version (GameCenterEntryVersion)",
        "UPLOAD_COMPLETE": "a state App Store Connect gives a picture (GameCenterPicture)"
    ]

    /// The heading after which the page lists variables no Swift source names.
    private static let outsideHeading = "## Outside armador's Swift sources"

    /// The package root, climbed from this file: `…/Tests/ArmadorCoreTests/<this>`.
    private static var packageRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // the package root
    }

    private static var pageURL: URL {
        packageRoot.appendingPathComponent("documentation/reference/environment.md")
    }

    /// Rule 1: a whole literal, not one preceded by a backslash (an escaped quote inside another string).
    private static let capitalLiteral = try? NSRegularExpression(
        pattern: #"(?<!\\)"([A-Z][A-Z0-9]*(?:_[A-Z0-9]*)+)""#
    )

    /// Rule 2: a literal subscripted from an environment dictionary.
    private static let environmentSubscript = try? NSRegularExpression(
        pattern: #"environment\["([A-Z][A-Z0-9_]*)"\]"#
    )

    /// Every name the Swift sources carry, by either rule, without the excluded literals.
    ///
    /// It expects files, so a `#filePath` climb that stops matching fails instead of finding nothing.
    private static func sourceNames() throws -> Set<String> {
        let sources = packageRoot.appendingPathComponent("Sources")
        let files = FileManager.default
            .enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(!files.isEmpty, "the #filePath climb must reach Sources and find Swift files there")
        let patterns = [capitalLiteral, environmentSubscript].compactMap(\.self)
        #expect(patterns.count == 2, "both recognition patterns must compile")
        var names: Set<String> = []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let range = NSRange(text.startIndex..., in: text)
            for pattern in patterns {
                for match in pattern.matches(in: text, range: range) {
                    if let captured = Range(match.range(at: 1), in: text) {
                        names.insert(String(text[captured]))
                    }
                }
            }
        }
        // The values App Store Connect takes for a leaderboard's attributes are capitals too.
        let leaderboardValues = GameCenterKind.leaderboard.choices.values.flatMap(\.self)
        return names.subtracting(notEnvironmentVariables.keys).subtracting(leaderboardValues)
    }

    /// The first backtick span of every table row before ``outsideHeading``.
    private static func pageEntries() throws -> [String] {
        let text = try String(contentsOf: pageURL, encoding: .utf8)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines.contains { $0 == outsideHeading }, "the page must keep the heading `\(outsideHeading)`")
        var entries: [String] = []
        for line in lines {
            if line == outsideHeading {
                break
            }
            guard line.hasPrefix("| `") else {
                continue
            }
            let afterTick = line.dropFirst(3)
            if let close = afterTick.firstIndex(of: "`") {
                entries.append(String(afterTick[..<close]))
            }
        }
        #expect(!entries.isEmpty, "the page must hold variable rows")
        return entries
    }

    /// The prefix a family entry stands for, or nil for a single variable.
    private static func familyPrefix(_ entry: String) -> String? {
        entry.firstIndex(of: "<").map { String(entry[..<$0]) }
    }

    @Test("every variable the sources name is on the page")
    func everySourceNameIsListed() throws {
        // Given: the names the sources carry and the rows of the page.
        let names = try Self.sourceNames()
        let entries = try Self.pageEntries()
        let exact = Set(entries.filter { Self.familyPrefix($0) == nil })
        let families = entries.compactMap(Self.familyPrefix)

        // When/Then: each name is a row, falls in a family row, or (a prefix literal) starts one.
        for name in names.sorted() {
            let listed: Bool = if name.hasSuffix("_") {
                entries.contains { $0.hasPrefix(name) }
            } else {
                exact.contains(name) || families.contains { name.hasPrefix($0) }
            }
            #expect(listed, "\(name) is named in Sources but missing from reference/environment.md")
        }
    }

    @Test("every variable the page says armador reads is still named by a source")
    func everyListedNameIsInTheSources() throws {
        // Given: the same names and rows.
        let names = try Self.sourceNames()
        let entries = try Self.pageEntries()

        // When/Then: a single variable is named exactly; a family's prefix is named or begins a name.
        // An exact row is not kept alive by a prefix literal alone, so a removed variable cannot hide
        // behind `TEST_RUNNER_`.
        for entry in entries {
            let named: Bool = if let prefix = Self.familyPrefix(entry) {
                names.contains { $0.hasPrefix(prefix) }
            } else {
                names.contains(entry)
            }
            #expect(named, "\(entry) is on the page but no Swift source names it any more")
        }
    }

    @Test("no variable is listed twice")
    func noDuplicateRows() throws {
        // Given: the rows of the page.
        let entries = try Self.pageEntries()

        // When: they are counted by name.
        let counts = Dictionary(entries.map { ($0, 1) }, uniquingKeysWith: +)

        // Then: each name has one row, so the page cannot contradict itself.
        for (entry, count) in counts where count > 1 {
            Issue.record("\(entry) has \(count) rows on reference/environment.md")
        }
    }
}
