//
//  SigningTeamErrorTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// `DEVELOPMENT_TEAM` has no default: an unset or blank team stops a release command before it starts,
/// with an error that says where a team comes from. The resolution itself is `DeveloperConfigTests`'.
@Suite("SigningTeamError")
struct SigningTeamErrorTests {
    @Test("the error names the variable and the developer's armador file")
    func errorDescription() {
        // Given/When: the error's text.
        let text = SigningTeamError().description

        // Then: it names the armador file, its tables, DEVELOPMENT_TEAM and CI.
        #expect(text.hasPrefix("No signing team"))
        #expect(text.contains("~/.config/armador/config.toml") && text.contains("[general]"))
        #expect(text.contains("DEVELOPMENT_TEAM") && text.contains("CI"))
    }
}
