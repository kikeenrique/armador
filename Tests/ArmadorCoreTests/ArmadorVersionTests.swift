//
//  ArmadorVersionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("armador's version — the one value --version, packaging and release tags read")
struct ArmadorVersionTests {
    @Test("the version is three numbers separated by dots, so the tag v<version> and the archive folder are well formed")
    func versionIsThreeNumbers() throws {
        // Given: the same pattern the packaging tasks accept.
        let pattern = try Regex(#"^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z][0-9A-Za-z.-]*)?$"#)

        // When/Then: the version matches it whole.
        #expect(armadorVersion.wholeMatch(of: pattern) != nil)
    }
}
