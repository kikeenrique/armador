//
//  DependencyReportTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("DependencyReport")
struct DependencyReportTests {
    // MARK: mise [tools]

    @Test("parses [tools] pins, both bare and quoted keys; ignores other sections/comments")
    func miseToolPins() {
        // Given: a [tools] table with a bare key, a comment and a quoted key, then an [env] table.
        let toml = """
        [tools]
        swiftlint = "0.64.0"
        # a comment
        "github:tuist/tuist" = "4.200.5"

        [env]
        swiftlint = "should-be-ignored"
        """
        // When: reading the tool pins.
        let pins = DependencyReport.miseToolPins(fromTOML: toml)
        // Then: only the [tools] entries, both key forms, in order.
        #expect(pins.map(\.name) == ["swiftlint", "github:tuist/tuist"])
        #expect(pins.map(\.version) == ["0.64.0", "4.200.5"])
    }

    // MARK: Package.resolved

    @Test("parses version and branch pins; throws for the wrong shape")
    func packagePins() throws {
        // Given: a Package.resolved with one version pin and one branch pin.
        let json = Data("""
        {"pins": [
          {"identity": "swift-argument-parser", "location": "https://github.com/apple/swift-argument-parser",
           "state": {"version": "1.5.0"}},
          {"identity": "some-fork", "location": "https://github.com/x/y",
           "state": {"branch": "main", "revision": "abcdef1234567890"}}
        ]}
        """.utf8)
        // When: parsing it, and then a document without `pins`.
        let pins = try DependencyReport.packagePins(fromResolved: json)
        // Then: both pins read with their state; the shapeless document throws.
        #expect(pins.count == 2)
        #expect(pins[0].version == "1.5.0")
        #expect(pins[1].branch == "main")
        #expect(pins[1].revision == "abcdef1234567890")
        #expect(throws: DependencyReport.ResolvedError.unparsable) {
            try DependencyReport.packagePins(fromResolved: Data("{}".utf8))
        }
    }

    // MARK: GitHub Actions

    @Test("extracts owner/repo@ref uses, including subpaths, de-duplicated")
    func actionUses() {
        // Given: a workflow using one action twice and another through a subpath.
        let workflow = """
        jobs:
          build:
            steps:
              - uses: actions/checkout@v4
              - uses: actions/cache/restore@v4
              - uses: actions/checkout@v4
        """
        // When: extracting its uses.
        let uses = DependencyReport.actionUses(inWorkflow: workflow)
        // Then: each repository once, the subpath dropped.
        #expect(uses == ["actions/checkout@v4", "actions/cache@v4"])
    }

    @Test("action row: major pin floats within its major")
    func actionRowMajorPin() {
        // Given: a `v4` pin. When: the latest is 4.2.1, then 5.0.0.
        // Then: current within its major, outdated across it.
        let sameMajor = DependencyReport.actionRow(repo: "actions/checkout", ref: "v4", latest: Semver(tag: "4.2.1"))
        #expect(sameMajor.outdated == false)
        #expect(sameMajor.note == "major pin")
        let newMajor = DependencyReport.actionRow(repo: "actions/checkout", ref: "v4", latest: Semver(tag: "5.0.0"))
        #expect(newMajor.outdated == true)
    }

    @Test("action row: sha pins and non-semver refs are not auto-judged")
    func actionRowUnjudged() {
        // Given: a SHA pin, a branch ref, and a tag lookup that failed.
        // When/Then: none is judged outdated; each row's note says why.
        let sha = String(repeating: "a", count: 40)
        let shaRow = DependencyReport.actionRow(repo: "x/y", ref: sha, latest: Semver(tag: "1.0.0"))
        #expect(shaRow.outdated == nil)
        #expect(shaRow.note == "sha pin — verify manually")
        #expect(DependencyReport.actionRow(repo: "x/y", ref: "main", latest: Semver(tag: "1.0.0")).note == "non-semver ref")
        #expect(DependencyReport.actionRow(repo: "x/y", ref: "v1", latest: nil).note == "tag lookup failed")
    }

    @Test("action row: exact semver pin outdated when behind")
    func actionRowExact() {
        // Given/When: an exact 1.2.0 pin against a 1.3.0 release. Then: outdated, with no note.
        let row = DependencyReport.actionRow(repo: "x/y", ref: "1.2.0", latest: Semver(tag: "1.3.0"))
        #expect(row.outdated == true)
        #expect(row.note.isEmpty)
    }

    // MARK: other pins

    @Test("other pins read BOTH toolchain versions out of mise.toml, the one place they live")
    func otherPins() {
        // Given: the `[env]` block's two toolchain pins, in the template shape mise.toml writes them.
        let toml = """
        XCODE_VERSION = "{{ env.XCODE_VERSION | default(value='26.6') }}"
        SIM_OS_VERSION = "{{ env.SIM_OS_VERSION | default(value='26.5') }}"
        """

        // When: the informational pin rows are built.
        let rows = DependencyReport.otherPins(miseTOML: toml)

        // Then: the Xcode pin first, then the runtime; no workflow is consulted, because none carries
        // an XCODE_VERSION literal to disagree with this one. No mise.toml gives no rows.
        #expect(rows.map(\.name) == ["XCODE_VERSION (mise.toml)", "SIM_OS_VERSION (mise.toml)"])
        #expect(rows[0].current == "26.6")
        #expect(rows[1].current == "26.5")
        #expect(DependencyReport.otherPins(miseTOML: nil).isEmpty)
    }

    // MARK: rendering

    @Test("summary counts outdated and network-unresolved rows")
    func summary() {
        // Given: one outdated, one current and one unresolved row.
        let rows = [
            DependencyRow(name: "a", current: "1", latest: "2", outdated: true),
            DependencyRow(name: "b", current: "1", latest: "1", outdated: false),
            DependencyRow(name: "c", current: "1", latest: "?", outdated: nil, note: "tag lookup failed")
        ]
        // When/Then: the summary counts the outdated and the unresolved ones.
        #expect(DependencyReport.summaryLine(rows: rows) == "1 outdated, 1 unresolved (network).")
    }

    @Test("renders an aligned table with STATUS column; empty → (none found)")
    func rendering() {
        // Given/When: a section with one outdated row, and an empty section.
        // Then: the first is a headed table with its status; the second says none was found.
        let text = DependencyReport.renderSection(title: "Tools", rows: [
            DependencyRow(name: "swiftlint", current: "0.64.0", latest: "0.65.0", outdated: true)
        ])
        #expect(text.contains("NAME"))
        #expect(text.contains("swiftlint"))
        #expect(text.contains("OUTDATED"))
        #expect(DependencyReport.renderSection(title: "Empty", rows: []).contains("(none found)"))
    }
}
