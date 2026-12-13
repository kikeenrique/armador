//
//  TuistTeamEnvironmentTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("TuistTeamEnvironment")
struct TuistTeamEnvironmentTests {
    private let text = """
    [general]
    team = "ABCDE12345"

    [app.Example]
    team = "FGHIJ67890"
    """

    @Test("A TUIST_DEVELOPMENT_TEAM already set is left as it is")
    func alreadySet() throws {
        // Given: the variable set, and a team in both the environment and the file.
        let environment = ["TUIST_DEVELOPMENT_TEAM": "KLMNO11111", "DEVELOPMENT_TEAM": "ABCDE12345"]

        // When
        let additions = try TuistTeamEnvironment.additions(environment: environment, fileText: text, app: "Example")

        // Then: nothing is added, so the child inherits the value set.
        #expect(additions.isEmpty)
    }

    @Test("DEVELOPMENT_TEAM wins over the file")
    func fromEnvironment() throws {
        // Given
        let environment = ["DEVELOPMENT_TEAM": "PQRST22222"]

        // When
        let additions = try TuistTeamEnvironment.additions(environment: environment, fileText: text, app: "Example")

        // Then
        #expect(additions == ["TUIST_DEVELOPMENT_TEAM": "PQRST22222"])
    }

    @Test("The app's section wins over [general]")
    func fromAppSection() throws {
        // Given / When
        let additions = try TuistTeamEnvironment.additions(environment: [:], fileText: text, app: "Example")

        // Then
        #expect(additions == ["TUIST_DEVELOPMENT_TEAM": "FGHIJ67890"])
    }

    @Test("[general] serves an app without a section, and no app name")
    func fromGeneralSection() throws {
        // Given / When
        let other = try TuistTeamEnvironment.additions(environment: [:], fileText: text, app: "Other")
        let unnamed = try TuistTeamEnvironment.additions(environment: [:], fileText: text, app: nil)

        // Then
        #expect(other == ["TUIST_DEVELOPMENT_TEAM": "ABCDE12345"])
        #expect(unnamed == ["TUIST_DEVELOPMENT_TEAM": "ABCDE12345"])
    }

    @Test("No variable, no file and no key add nothing")
    func nothingResolves() throws {
        // Given / When: no file at all, then a file without a team.
        let noFile = try TuistTeamEnvironment.additions(environment: [:], fileText: nil, app: "Example")
        let noKey = try TuistTeamEnvironment.additions(environment: [:],
                                                       fileText: "[general]\ncopyright_owner = \"Example Ltd\"\n",
                                                       app: "Example")

        // Then
        #expect(noFile.isEmpty)
        #expect(noKey.isEmpty)
    }

    @Test("A blank variable counts as unset")
    func blankIsUnset() throws {
        // Given: both variables blank.
        let environment = ["TUIST_DEVELOPMENT_TEAM": "  ", "DEVELOPMENT_TEAM": ""]

        // When
        let additions = try TuistTeamEnvironment.additions(environment: environment, fileText: text, app: "Example")

        // Then: the blank TUIST_DEVELOPMENT_TEAM is replaced, and the blank DEVELOPMENT_TEAM gives way to the file.
        #expect(additions == ["TUIST_DEVELOPMENT_TEAM": "FGHIJ67890"])
    }

    @Test("A file that does not parse throws")
    func unreadableFile() {
        // Given / When / Then
        #expect(throws: DeveloperConfigError.self) {
            try TuistTeamEnvironment.additions(environment: [:], fileText: "[general\nteam = ", app: nil)
        }
    }
}
