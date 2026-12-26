//
//  AssetCatalogTraitSetWarningTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The one warning a build lets through: which line it is, what the filter does with it, and how the run
//  says it. What xcsift makes of the lines that pass is `XcsiftTraitSetWarningTests`.
//

import ArmadorCore
import Testing

@Suite("The asset catalog tool's trait-set warning is the one a build lets through")
struct AssetCatalogTraitSetWarningTests {
    private static let line = "/repo/Projects/Application/Resources/Assets.xcassets: warning: "
        + "Could not get trait set for device Watch8,3 with version 27.3"

    @Test("the whole line is the warning, with or without its catalog, whatever the device model and the version",
          arguments: [
              line,
              "/repo/App Phone/Media.xcassets: warning: Could not get trait set for device Watch99,1 with version 27.0",
              "/Assets.xcassets: warning: Could not get trait set for device Example1,2 with version 30.1.2",
              // Without a path, as an app reported it from a call that compiles two catalogs.
              "warning: Could not get trait set for device AppleTV18,1 with version 27.3",
              "warning: Could not get trait set for device RealityDevice14,1 with version 27.3"
          ])
    func matchesTheWarning(line: String) {
        // Given/When/Then: a line of the exact shape, with values of its own.
        #expect(AssetCatalogTraitSetWarning.matches(line))
    }

    @Test("any other line is not the warning", arguments: [
        // Another warning of the same tool.
        "/repo/Assets.xcassets:./Probe.imageset/[universal][][]: warning: The file \"Probe.png\" for the image set "
            + "\"Probe\" does not exist.",
        "/repo/Assets.xcassets: warning: The app icon set \"AppIcon\" has an unassigned child.",
        // The same text as an error.
        "/repo/Assets.xcassets: error: Could not get trait set for device Watch8,3 with version 27.3",
        // The text inside a longer line.
        "note: \(line)",
        "\(line) and more",
        "/repo/App.swift:4:1: error: \(line)",
        // A path that is no asset catalog, and the form without a path with something around it.
        "/repo/Assets.bundle: warning: Could not get trait set for device Watch8,3 with version 27.3",
        " warning: Could not get trait set for device Watch8,3 with version 27.3",
        ": warning: Could not get trait set for device Watch8,3 with version 27.3",
        "error: Could not get trait set for device Watch8,3 with version 27.3",
        "warning: Could not get trait set for device Watch8,3 with version 27.3 and more",
        // A model or a version missing.
        "/repo/Assets.xcassets: warning: Could not get trait set for device  with version 27.3",
        "/repo/Assets.xcassets: warning: Could not get trait set for device Watch8,3 with version ",
        ""
    ])
    func refusesEverythingElse(line: String) {
        // Given/When/Then: a line that differs from the shape in one respect.
        #expect(!AssetCatalogTraitSetWarning.matches(line))
    }

    @Test("the filter holds back the warning alone, and records each different line once")
    func filterRecordsWhatItHoldsBack() {
        // Given: a build's lines, with the warning printed twice for one catalog and once without a path.
        let other = "warning: Could not get trait set for device AppleTV18,1 with version 27.3"
        let kept = ["/* com.apple.actool.notices */", "/repo/App.swift:4:1: warning: unused", "** TEST BUILD SUCCEEDED **"]
        let letThrough = LetThroughWarnings()
        var filter = AssetCatalogTraitSetFilter(boundary: nil, recordingIn: letThrough)

        // When: they are read through the filter.
        let admitted = ([kept[0], Self.line, Self.line, other] + kept.dropFirst()).filter { filter.admits($0) }

        // Then: every other line passes, and the record holds the two different lines in order.
        #expect(admitted == kept)
        #expect(letThrough.lines == [Self.line, other])
    }

    @Test("of the tool's block as a TV build's log holds it, only the line without a path is held back",
          arguments: ["AppleTV18,1", "RealityDevice14,1"])
    func filterReadsTheBlockWithoutAPath(model: String) {
        // Given: the block of a call that compiles two catalogs, as an app's session copied it from its log:
        // the notices heading, the warning with nothing before it, then the results heading and its file.
        let warning = "warning: Could not get trait set for device \(model) with version 27.3"
        let block = [
            "/* com.apple.actool.notices */",
            warning,
            "/* com.apple.actool.compilation-results */",
            "/repo/DerivedData/Build/Intermediates.noindex/App.build/assetcatalog_generated_info.plist_thinned"
        ]
        let letThrough = LetThroughWarnings()
        var filter = AssetCatalogTraitSetFilter(boundary: nil, recordingIn: letThrough)

        // When: the block is read through the filter.
        let admitted = block.filter { filter.admits($0) }

        // Then: the three other lines pass, and the warning is the one line recorded.
        #expect(admitted == [block[0], block[2], block[3]])
        #expect(letThrough.lines == [warning])
    }

    @Test("a line after xcodebuild's marker is refused by the boundary and not recorded")
    func filterKeepsTheBoundary() {
        // Given: a filter over the build's boundary, and the warning's text in what Tuist prints afterwards.
        let letThrough = LetThroughWarnings()
        var filter = AssetCatalogTraitSetFilter(boundary: XcodebuildOutputBoundary(), recordingIn: letThrough)

        // When: the marker, the warning and another line go by.
        let admitted = ["** BUILD SUCCEEDED **", Self.line, "debug"].filter { filter.admits($0) }

        // Then: only the marker passes, and nothing is said to be let through.
        #expect(admitted == ["** BUILD SUCCEEDED **"])
        #expect(letThrough.lines.isEmpty)
    }

    @Test("the run's notice is one message holding every line let through, and none without one")
    func notice() throws {
        // Given/When: the notice for two lines, and for none.
        let notice = try #require(AssetCatalogTraitSetWarning.notice(for: [Self.line, "second"]))

        // Then: a heading, then each line whole.
        let lines = notice.split(separator: "\n").map(String.init)
        #expect(lines.count == 3)
        #expect(lines.first?.hasPrefix("⚠︎ warning let through") == true)
        #expect(lines.dropFirst().map { $0.drop { $0 == " " } } == [Self.line[...], "second"])
        #expect(AssetCatalogTraitSetWarning.notice(for: []) == nil)
    }
}
