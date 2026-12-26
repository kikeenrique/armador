//
//  ReleaseVersionTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// The versioning rules of ADR-0002: UTC date-time build number, zero-padded CalVer marketing,
/// numeric-only fields, and the uint32 ceiling.
@Suite("ReleaseVersion")
struct ReleaseVersionTests {
    private func utcDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) throws -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.timeZone = TimeZone(identifier: "UTC")
        return try #require(Calendar(identifier: .gregorian).date(from: components))
    }

    @Test("build number is UTC YYMMDDHHMM, zero-padded")
    func buildNumberFormat() throws {
        // Given: an instant in UTC.
        let date = try utcDate(year: 2026, month: 7, day: 16, hour: 14, minute: 30)
        // When/Then: its build number is YYMMDDHHMM.
        #expect(VersionComputer.buildNumber(from: date) == "2607161430")
    }

    @Test("build number pads single-digit month/day/hour/minute")
    func buildNumberPadding() throws {
        // Given: an instant whose fields are all single digits.
        let date = try utcDate(year: 2026, month: 1, day: 3, hour: 4, minute: 5)
        // When/Then: every field is zero-padded to two digits.
        #expect(VersionComputer.buildNumber(from: date) == "2601030405")
    }

    @Test("marketing is YYYY.MM.MICRO with zero-padded month")
    func marketingFormat() {
        // Given/When/Then: the month is padded and the micro counter kept as given.
        #expect(VersionComputer.marketing(year: 2026, month: 7, micro: 100) == "2026.07.100")
        #expect(VersionComputer.marketing(year: 2026, month: 12, micro: 101) == "2026.12.101")
    }

    @Test("the next version is one past the month's highest tag, or the month's first", arguments: [
        ([], "2026.12.100"),
        (["v2026.12.100"], "2026.12.101"),
        // The counter is a number, so 100 is past 99.
        (["v2026.12.100", "v2026.12.99"], "2026.12.101"),
        (["v0.1.9", "v2026.11.104", "v2025.12.107"], "2026.12.100"),
        (["v2026.12.100", "v2026.12.105-rc.1", "v2026.12.106_2612010900", "2026.12.107", "v2026.12.0108"], "2026.12.101")
    ])
    func nextFromTags(tags: [String], expected: String) {
        // Given: the repository's tags, and a declared version of an earlier month.
        // When: the version of December 2026 is computed.
        let next = VersionComputer.nextMarketing(year: 2026, month: 12, tags: tags, tagsAtHead: [], declared: "0.1.9")

        // Then: only tags of exactly that month's shape count.
        #expect(next == expected)
    }

    @Test("a declared version of this month is released again until its tag is behind HEAD", arguments: [
        // No tag of it: the run stopped between the version's commit and the tag.
        (["v2026.12.100"], [], "2026.12.101"),
        // Its tag at HEAD: the run stopped after the tag.
        (["v2026.12.100", "v2026.12.101"], ["v2026.12.101"], "2026.12.101"),
        // Its tag at another commit: that release is past.
        (["v2026.12.100", "v2026.12.101"], [], "2026.12.102")
    ])
    func nextFromDeclared(tags: [String], tagsAtHead: [String], expected: String) {
        // Given: sources that declare 2026.12.101, and where its tag is.
        // When: the version of December 2026 is computed.
        let next = VersionComputer.nextMarketing(year: 2026,
                                                 month: 12,
                                                 tags: tags,
                                                 tagsAtHead: tagsAtHead,
                                                 declared: "2026.12.101")

        // Then: an unfinished release keeps its version, a past one does not.
        #expect(next == expected)
    }

    @Test("a declared version of another month or with a suffix is not released again", arguments: [
        "2026.11.100", "2026.12.100-rc.1", ""
    ])
    func nextIgnoresOtherDeclared(declared: String) {
        // Given: a declared version with no tag, of another shape than this month's.
        // When/Then: the month starts its own count.
        #expect(VersionComputer.nextMarketing(year: 2026, month: 12, tags: [], tagsAtHead: [], declared: declared)
            == "2026.12.100")
    }

    @Test("the next version of a January keeps the month's zero")
    func nextInJanuary() {
        // Given: a tag of the month, and one whose month has no zero.
        let tags = ["v2027.01.100", "v2027.1.105"]

        // When: the version of January 2027 is computed.
        let next = VersionComputer.nextMarketing(year: 2027, month: 1, tags: tags, tagsAtHead: [], declared: nil)

        // Then: the padded tag alone counts, and the answer is padded.
        #expect(next == "2027.01.101")
    }

    @Test("valid version fields are 1–3 numeric components", arguments: [
        "2026.07.100", "2607161430", "1", "1.2", "1.2.3"
    ])
    func acceptsValidFields(_ value: String) {
        // Given/When/Then: a field of 1–3 integer components is valid.
        #expect(VersionComputer.isValidVersionField(value))
    }

    @Test("rejects letters, empty components, and >3 components", arguments: [
        "2026.07.100a", "1..2", "1.2.3.4", "", "v1.0", "1.0-beta"
    ])
    func rejectsInvalidFields(_ value: String) {
        // Given/When/Then: anything else is refused.
        #expect(!VersionComputer.isValidVersionField(value))
    }

    @Test("YYMMDDHHMM fits the uint32 ceiling; the 12-digit form overflows it")
    func ceiling() {
        // Given/When/Then: the 10-digit build fits, a 12-digit one or a non-number does not.
        #expect(VersionComputer.fitsBuildCeiling("2607161430")) // ≈2.6e9 < uint32 max (≈4.29e9)
        #expect(!VersionComputer.fitsBuildCeiling("202607161430")) // ≈2e11, overflows
        #expect(!VersionComputer.fitsBuildCeiling("not-a-number"))
    }

    @Test("tag combines marketing + build with an underscore separator")
    func tag() {
        // Given/When/Then: the tag is `v<marketing>_<build>`.
        #expect(ReleaseVersion(marketing: "2026.07.100", build: "2607181747").tag == "v2026.07.100_2607181747")
        #expect(ReleaseVersion(marketing: "2026.12.101", build: "2612010900").tag == "v2026.12.101_2612010900")
    }

    @Test("Organizer date folder derives YYYY-MM-DD from the build number")
    func organizerDateFolder() {
        // Given/When/Then: the folder is the build number's date, not the wall clock's.
        #expect(ReleaseVersion(marketing: "2026.07.100", build: "2607161430").organizerDateFolder == "2026-07-16")
        #expect(ReleaseVersion(marketing: "2026.01.100", build: "2601030405").organizerDateFolder == "2026-01-03")
    }

    @Test("Organizer date folder falls back to a stable name for a non-date build override")
    func organizerDateFolderFallback() {
        // Given/When/Then: a build number that is not a date falls back to the fixed folder.
        #expect(ReleaseVersion(marketing: "1.0", build: "42").organizerDateFolder == "ExampleApp")
        #expect(ReleaseVersion(marketing: "1.0", build: "abcdef1234").organizerDateFolder == "ExampleApp")
    }
}
