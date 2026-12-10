//
//  DeveloperConfigTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import ReleaseCore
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
        let environment = ["DEVELOPMENT_TEAM": "ENVTEAM001", "ASC_KEY_ID": "ENVKEY0001", "ASC_P8_PATH": "/ci/key.p8"]

        // When: the settings are resolved.
        let settings = try DeveloperConfig.resolve(environment: environment, fileText: file)

        // Then: each variable wins; the file's issuer never pairs with the environment's key; the
        // copyright, which no variable overrides, is the file's.
        #expect(settings.team == "ENVTEAM001")
        #expect(settings.ascKeyID == "ENVKEY0001" && settings.ascIssuerID == nil)
        #expect(settings.ascKeyPath == "/ci/key.p8")
        #expect(settings.copyrightOwner == "Example Ltd")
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

        // When: resolved with and without the app's name.
        let fromApp = try DeveloperConfig.resolve(environment: [:], fileText: text, organizationName: "App Org")
        let fromFile = try DeveloperConfig.resolve(environment: [:], fileText: text, organizationName: nil)

        // Then: the app, then the file.
        #expect(fromApp.copyrightOwner == "App Org")
        #expect(fromFile.copyrightOwner == "File Owner")
    }

    @Test("The App Store Connect key is the file's alone, whatever the environment holds")
    func ascKeyFromFileOnly() throws {
        // Given: the file, and ASC variables that the credentials resolver ranks later.
        let environment = ["HOME": "/home/dev", "ASC_KEY_ID": "ENVKEY0001", "ASC_P8_PATH": "/ci/key.p8"]

        // When: the file's key is read.
        let key = try DeveloperConfig.ascKey(environment: environment, fileText: file, path: "/cfg/config.toml")

        // Then: the file's three values, `~/` expanded, and the file's path for messages.
        #expect(key == ASCDeveloperKey(keyID: "FILEKEY001",
                                       issuerID: "file-issuer",
                                       keyPath: "/home/dev/keys/AuthKey.p8",
                                       file: "/cfg/config.toml"))
    }

    @Test("A file without a key id names no App Store Connect key")
    func ascKeyAbsent() throws {
        // Given / When: a file holding only the team.
        let key = try DeveloperConfig.ascKey(environment: [:], fileText: "[signing]\nteam = \"T\"\n", path: "c")

        // Then: no key.
        #expect(key == nil)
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
