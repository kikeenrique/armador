//
//  SemverTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("Semver")
struct SemverTests {
    @Test("parses plain, v-prefixed, and refs/tags/ tags")
    func parses() {
        // Given/When/Then: each tag shape parses to its numeric parts.
        #expect(Semver(tag: "1.2.3")?.parts == [1, 2, 3])
        #expect(Semver(tag: "v7")?.parts == [7])
        #expect(Semver(tag: "refs/tags/1.5.0")?.parts == [1, 5, 0])
    }

    @Test("rejects prereleases and text-prefixed / unrelated tags")
    func rejects() {
        // Given/When/Then: a prerelease, a text-prefixed tag and a name are not versions.
        #expect(Semver(tag: "1.0.0-rc.1") == nil)
        #expect(Semver(tag: "docs-2") == nil)
        #expect(Semver(tag: "swiftlint-0.64.0") == nil) // textual prefix, not a v/V/empty prefix
        #expect(Semver(tag: "nightly") == nil)
    }

    @Test("orders by numeric component; comparison zero-pads shorter versions")
    func ordering() throws {
        // Given: versions that order differently as numbers than as text, and a shorter spelling.
        let v120 = try #require(Semver(tag: "1.2.0"))
        let v1100 = try #require(Semver(tag: "1.10.0"))
        let v2 = try #require(Semver(tag: "2"))
        let v199 = try #require(Semver(tag: "1.9.9"))
        let v12 = try #require(Semver(tag: "1.2"))

        // When/Then: they compare by numeric component.
        #expect(v120 < v1100)
        #expect(v2 > v199)
        // `<` zero-pads, so neither 1.2 < 1.2.0 nor 1.2 > 1.2.0 holds.
        #expect(!(v12 < v120))
        #expect(!(v120 < v12))
    }

    @Test("latest picks the greatest parseable tag, ignoring junk")
    func latest() {
        // Given: versions mixed with tags that are not versions.
        let tags = ["1.0.0", "docs-9", "1.2.0", "1.0.0-rc.5", "v1.1.0"]

        // When/Then: the greatest version wins, and a list with none gives nil.
        #expect(Semver.latest(fromTags: tags)?.raw == "1.2.0")
        #expect(Semver.latest(fromTags: ["nightly", "main"]) == nil)
    }

    @Test("tagNames strips refs/tags and ^{} deref markers from ls-remote output")
    func tagNames() {
        // Given: `git ls-remote --tags` output with a dereferenced tag.
        let output = "abc123\trefs/tags/1.0.0\ndef456\trefs/tags/1.1.0^{}\n"

        // When/Then: only the bare tag names remain.
        #expect(Semver.tagNames(fromLsRemote: output) == ["1.0.0", "1.1.0"])
    }
}
