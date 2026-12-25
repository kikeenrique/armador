//
//  PinExampleTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

/// Holds the two pages that tell an app which armador to pin, `README.md` and
/// `documentation/reference/app-conventions.md`, to the version this tree declares.
///
/// The release task sets both in the commit that sets the version; this suite fails when they part.
@Suite("The pin examples name the version this tree declares")
struct PinExampleTests {
    /// The package root, climbed from this file: `…/Tests/ArmadorCoreTests/<this>`.
    private static var packageRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // the package root
    }

    /// The version the pages must name, or nil when they are not judged: the release task leaves the
    /// pages at the last plain release when a tag has a suffix, since an app is not told to pin a
    /// release candidate.
    private static var expectedVersion: String? {
        armadorVersion.contains("-") ? nil : armadorVersion
    }

    private static func page(_ path: String) throws -> String {
        try String(contentsOf: packageRoot.appendingPathComponent(path), encoding: .utf8)
    }

    /// The version of every `"github:<owner>/armador" = "<version>"` on a page.
    private static func pinnedVersions(in text: String) -> [String] {
        text.matches(of: #/"github:[^"\/]+\/armador" = "([^"]*)"/#).map { String($0.1) }
    }

    @Test("the README's pin line and the tag in its sentence name the version")
    func readmeNamesTheVersion() throws {
        // Given: the declared version, without a suffix, and the README.
        guard let version = Self.expectedVersion else {
            return
        }
        let text = try Self.page("README.md")

        // When: the pin lines and the sentence's tag are read.
        let pins = Self.pinnedVersions(in: text)
        let tags = text.matches(of: #/resolves the `v([^`]*)` tag/#).map { String($0.1) }

        // Then: there is one of each, and it names that version.
        #expect(pins == [version], "the pin line in README.md")
        #expect(tags == [version], "the tag in README.md's sentence above the pin line")
    }

    @Test("the conventions page's pin line names the version")
    func conventionsPageNamesTheVersion() throws {
        // Given: the declared version, without a suffix, and the conventions page.
        guard let version = Self.expectedVersion else {
            return
        }
        let text = try Self.page("documentation/reference/app-conventions.md")

        // When: its pin lines are read.
        let pins = Self.pinnedVersions(in: text)

        // Then: there is one, and it names that version.
        #expect(pins == [version], "the pin line in documentation/reference/app-conventions.md")
    }

    @Test("only the newest upgrading section may lead to the next release")
    func olderUpgradingSectionsNameTheirRelease() throws {
        // Given: the conventions page of a version without a suffix, cut at its `## ` headings.
        guard Self.expectedVersion != nil else {
            return
        }
        let text = try Self.page("documentation/reference/app-conventions.md")
        let sections = text.components(separatedBy: "\n## ").filter { $0.hasPrefix("Upgrading from ") }
        #expect(!sections.isEmpty, "the page must hold `## Upgrading from` sections")

        // When: the newest, which the page keeps last, is set aside.
        let older = sections.dropLast()

        // Then: each of the others says which release it leads to.
        for section in older {
            let heading = section.prefix { $0 != "\n" }
            let namesNoRelease = section.contains("to the next release")
            #expect(!namesNoRelease, "§ \(heading) still says \"to the next release\"")
        }
    }
}
