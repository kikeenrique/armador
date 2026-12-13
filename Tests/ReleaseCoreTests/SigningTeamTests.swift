//
//  SigningTeamTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// `DEVELOPMENT_TEAM` has no default: an unset or blank team stops a release command before it starts.
@Suite("SigningTeam")
struct SigningTeamTests {
    @Test("an unset, empty or whitespace-only team is an error", arguments: [nil, "", "   ", "\t\n"])
    func unset(value: String?) {
        // Given: an environment whose DEVELOPMENT_TEAM is absent or blank.
        let environment = value.map { ["DEVELOPMENT_TEAM": $0] } ?? [:]

        // When/Then: resolving it throws instead of handing an empty team to xcodebuild.
        #expect(throws: SigningTeamError()) {
            try SigningTeam.resolve(environment: environment)
        }
    }

    @Test("a set team is returned trimmed")
    func set() throws {
        // Given: a team surrounded by whitespace.
        let environment = ["DEVELOPMENT_TEAM": "  ABCDE12345 "]

        // When: it is resolved.
        let team = try SigningTeam.resolve(environment: environment)

        // Then: the identifier alone.
        #expect(team == "ABCDE12345")
    }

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
