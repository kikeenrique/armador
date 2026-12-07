//
//  ArmadorVersionTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("armador's version — the one value --version, packaging and release tags read")
struct ArmadorVersionTests {
    @Test("the version is a semantic version, so the tag v<version> and the archive folder are well formed")
    func versionIsSemantic() throws {
        // Given: the same pattern the packaging tasks accept.
        let pattern = try Regex(#"^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z][0-9A-Za-z.-]*)?$"#)

        // When/Then: the version matches it whole.
        #expect(armadorVersion.wholeMatch(of: pattern) != nil)
    }
}
