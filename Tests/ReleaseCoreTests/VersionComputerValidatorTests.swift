//
//  VersionComputerValidatorTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("VersionComputer validators")
struct VersionComputerValidatorTests {
    @Test("isValidVersionField accepts 1–3 integer components, rejects the rest")
    func versionField() {
        // Given/When/Then: 1–3 integer components pass; four, a letter or an empty component do not.
        #expect(VersionComputer.isValidVersionField("1"))
        #expect(VersionComputer.isValidVersionField("2026.07.100"))
        #expect(VersionComputer.isValidVersionField("1.2.3"))
        #expect(!VersionComputer.isValidVersionField("1.2.3.4"))
        #expect(!VersionComputer.isValidVersionField("1.x"))
        #expect(!VersionComputer.isValidVersionField("1..2"))
        #expect(!VersionComputer.isValidVersionField(""))
    }

    @Test("fitsBuildCeiling holds within the uint32 field ceiling")
    func buildCeiling() {
        // Given/When/Then: values within uint32 fit; larger ones and non-numbers do not.
        #expect(VersionComputer.fitsBuildCeiling("2607190836")) // ~2.6e9 < uint32 max
        #expect(VersionComputer.fitsBuildCeiling("0"))
        #expect(!VersionComputer.fitsBuildCeiling("999999999999")) // 12-digit YYYYMMDDHHMM overflows
        #expect(!VersionComputer.fitsBuildCeiling("not-a-number"))
    }
}
