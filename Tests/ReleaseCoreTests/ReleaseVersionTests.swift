//
//  ReleaseVersionTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Locks the versioning rules ADR-0020 facet c depends on: UTC date-time build number, zero-padded
//  CalVer marketing, numeric-only fields, and the uint32 ceiling.
//

import Foundation
import Testing
@testable import ReleaseCore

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
        let date = try utcDate(year: 2026, month: 7, day: 16, hour: 14, minute: 30)
        #expect(VersionComputer.buildNumber(from: date) == "2607161430")
    }

    @Test("build number pads single-digit month/day/hour/minute")
    func buildNumberPadding() throws {
        let date = try utcDate(year: 2026, month: 1, day: 3, hour: 4, minute: 5)
        #expect(VersionComputer.buildNumber(from: date) == "2601030405")
    }

    @Test("marketing is YYYY.MM.MICRO with zero-padded month")
    func marketingFormat() {
        #expect(VersionComputer.marketing(year: 2026, month: 7, micro: 100) == "2026.07.100")
        #expect(VersionComputer.marketing(year: 2026, month: 12, micro: 101) == "2026.12.101")
    }

    @Test("valid version fields are 1–3 numeric components", arguments: [
        "2026.07.100", "2607161430", "1", "1.2", "1.2.3"
    ])
    func acceptsValidFields(_ value: String) {
        #expect(VersionComputer.isValidVersionField(value))
    }

    @Test("rejects letters, empty components, and >3 components", arguments: [
        "2026.07.100a", "1..2", "1.2.3.4", "", "v1.0", "1.0-beta"
    ])
    func rejectsInvalidFields(_ value: String) {
        #expect(!VersionComputer.isValidVersionField(value))
    }

    @Test("YYMMDDHHMM fits the uint32 ceiling; the 12-digit form overflows it")
    func ceiling() {
        #expect(VersionComputer.fitsBuildCeiling("2607161430")) // ≈2.6e9 < uint32 max (≈4.29e9)
        #expect(!VersionComputer.fitsBuildCeiling("202607161430")) // ≈2e11, overflows
        #expect(!VersionComputer.fitsBuildCeiling("not-a-number"))
    }

    @Test("tag combines marketing + build with an underscore separator")
    func tag() {
        #expect(ReleaseVersion(marketing: "2026.07.100", build: "2607181747").tag == "v2026.07.100_2607181747")
        #expect(ReleaseVersion(marketing: "2026.12.101", build: "2612010900").tag == "v2026.12.101_2612010900")
    }

    @Test("Organizer date folder derives YYYY-MM-DD from the build number")
    func organizerDateFolder() {
        #expect(ReleaseVersion(marketing: "2026.07.100", build: "2607161430").organizerDateFolder == "2026-07-16")
        #expect(ReleaseVersion(marketing: "2026.01.100", build: "2601030405").organizerDateFolder == "2026-01-03")
    }

    @Test("Organizer date folder falls back to a stable name for a non-date build override")
    func organizerDateFolderFallback() {
        #expect(ReleaseVersion(marketing: "1.0", build: "42").organizerDateFolder == "ExampleApp")
        #expect(ReleaseVersion(marketing: "1.0", build: "abcdef1234").organizerDateFolder == "ExampleApp")
    }
}
