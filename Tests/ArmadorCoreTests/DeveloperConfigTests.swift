//
//  DeveloperConfigTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("DeveloperConfig")
struct DeveloperConfigTests {
    private let file = """
    # The developer's own facts.
    [signing]
    team = "FILETEAM01"

    [app_store_connect]
    key_id = "FILEKEY001"   # the key's id
    issuer_id = "file-issuer"
    key_path = "~/keys/AuthKey.p8"

    [organization]
    name = "Example Ltd"

    [copyright]
    notice = "All rights \\"reserved\\"."
    """

    @Test("The file lives under XDG_CONFIG_HOME, else under ~/.config")
    func location() {
        // Given / When / Then: each variable, and neither.
        #expect(DeveloperConfig.path(environment: ["XDG_CONFIG_HOME": "/cfg", "HOME": "/home/dev"])
            == "/cfg/armador/config.toml")
        #expect(DeveloperConfig.path(environment: ["HOME": "/home/dev"]) == "/home/dev/.config/armador/config.toml")
        #expect(DeveloperConfig.path(environment: [:]) == nil)
    }

    @Test("Without the environment every fact comes from the file")
    func fromFile() throws {
        // Given: the file and an environment with only a home folder.
        // When: the settings are resolved.
        let settings = try DeveloperConfig.resolve(environment: ["HOME": "/home/dev"], fileText: file)

        // Then: the file's values, `~/` expanded, the escapes decoded and the organisation as owner.
        #expect(settings == DeveloperSettings(team: "FILETEAM01",
                                              ascKeyID: "FILEKEY001",
                                              ascIssuerID: "file-issuer",
                                              ascKeyPath: "/home/dev/keys/AuthKey.p8",
                                              organization: "Example Ltd",
                                              copyrightOwner: "Example Ltd",
                                              copyrightNotice: "All rights \"reserved\"."))
    }

    @Test("The environment wins over the file, and the key id brings its own issuer")
    func environmentWins() throws {
        // Given: CI-style variables beside the file; ASC_ISSUER_ID unset.
        let environment = ["DEVELOPMENT_TEAM": "ENVTEAM001", "ASC_KEY_ID": "ENVKEY0001", "ASC_P8_PATH": "/ci/key.p8",
                           "COPYRIGHT_OWNER": "Env Owner", "COPYRIGHT_NOTICE": " "]

        // When: the settings are resolved.
        let settings = try DeveloperConfig.resolve(environment: environment, fileText: file)

        // Then: each variable wins; the file's issuer never pairs with the environment's key; a blank
        // variable falls through to the file.
        #expect(settings.team == "ENVTEAM001")
        #expect(settings.ascKeyID == "ENVKEY0001" && settings.ascIssuerID == nil)
        #expect(settings.ascKeyPath == "/ci/key.p8")
        #expect(settings.copyrightOwner == "Env Owner")
        #expect(settings.copyrightNotice == "All rights \"reserved\".")
    }

    @Test("Without a file only the environment counts, as on CI")
    func noFile() throws {
        // Given / When: no file and one variable.
        let settings = try DeveloperConfig.resolve(environment: ["DEVELOPMENT_TEAM": "ENVTEAM001"], fileText: nil)

        // Then: that variable, nothing else.
        #expect(settings == DeveloperSettings(team: "ENVTEAM001"))
    }

    @Test("The app's Tuist organizationName wins over the file for the copyright owner")
    func organizationNameWins() throws {
        // Given: a file with an owner, and an app whose manifest names its organisation.
        let text = "[copyright]\nowner = \"File Owner\"\n"

        // When: resolved with and without the variable.
        let fromApp = try DeveloperConfig.resolve(environment: [:], fileText: text, organizationName: "App Org")
        let fromVariable = try DeveloperConfig.resolve(environment: ["COPYRIGHT_OWNER": "Env Owner"], fileText: text,
                                                       organizationName: "App Org")
        let fromFile = try DeveloperConfig.resolve(environment: [:], fileText: text, organizationName: nil)

        // Then: variable, then app, then file.
        #expect(fromVariable.copyrightOwner == "Env Owner")
        #expect(fromApp.copyrightOwner == "App Org")
        #expect(fromFile.copyrightOwner == "File Owner")
    }

    @Test("Anything outside the subset is refused with its line", arguments: [
        ("[signing]\nteam = ABC\n", DeveloperConfigError.syntax(line: 2, text: "team = ABC")),
        ("[signing]\nteam = 'ABC'\n", .syntax(line: 2, text: "team = 'ABC'")),
        ("[signing.extra]\n", .syntax(line: 1, text: "[signing.extra]")),
        ("[signing]\nteam = \"A\" trailing\n", .syntax(line: 2, text: "team = \"A\" trailing")),
        ("[signing]\nteam = \"A\\q\"\n", .syntax(line: 2, text: "team = \"A\\q\"")),
        ("[signing]\nteam = \"unterminated\n", .syntax(line: 2, text: "team = \"unterminated")),
        ("[signing]\nteam = \"A\"\nteam = \"B\"\n", .duplicate(line: 3, name: "signing.team")),
        ("[signing]\n[signing]\n", .duplicate(line: 2, name: "[signing]")),
        ("[signing]\nteem = \"A\"\n", .unknown(line: 2, name: "signing.teem")),
        ("\n[colours]\nmain = \"red\"\n", .unknown(line: 3, name: "[colours]")),
        ("team = \"A\"\n", .unknown(line: 1, name: "team"))
    ])
    func refused(text: String, expected: DeveloperConfigError) {
        // Given: a file with one bad line. When: it is resolved.
        // Then: the error names that line.
        #expect(throws: expected) { try DeveloperConfig.resolve(environment: [:], fileText: text) }
        #expect(expected.message(file: "config.toml").hasPrefix("config.toml:"))
    }
}
