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
    private let text = """
    # The developer's own values.
    [general]
    team = "GENTEAM001"   # every app's team
    copyright_owner = "General Owner"
    copyright_notice = "All rights \\"reserved\\"."
    sign_identity = "Developer ID Application: Example Ltd (GENTEAM001)"
    notary_profile = "example-notary"

    [app.Example]
    team = "APPTEAM001"
    copyright_owner = "  "

    [app."My App"]
    copyright_owner = "Quoted Owner"
    """

    private func file() throws -> DeveloperConfigFile {
        try DeveloperConfigFile(text: text)
    }

    @Test("The file lives under XDG_CONFIG_HOME, else under ~/.config")
    func location() {
        // Given / When / Then: each variable, a blank one, and neither.
        #expect(DeveloperConfig.path(environment: ["XDG_CONFIG_HOME": "/cfg", "HOME": "/home/dev"])
            == "/cfg/armador/config.toml")
        #expect(DeveloperConfig.path(environment: ["XDG_CONFIG_HOME": " ", "HOME": "/home/dev"])
            == "/home/dev/.config/armador/config.toml")
        #expect(DeveloperConfig.path(environment: [:]) == nil)
    }

    @Test("The team is DEVELOPMENT_TEAM, then the app's table, then [general]")
    func teamPrecedence() throws {
        // Given: the file, with a team in [general] and in [app.Example].
        let file = try file()

        // When: resolved with the variable, for the app, for another app and without facts.
        let fromVariable = try DeveloperConfig.team(environment: ["DEVELOPMENT_TEAM": " ENVTEAM001 "], file: file,
                                                    app: "Example")
        let fromApp = DeveloperConfig.resolve(.team, environment: [:], file: file, app: "Example")
        let fromGeneral = DeveloperConfig.resolve(.team, environment: [:], file: file, app: "Other")
        let withoutFacts = DeveloperConfig.resolve(.team, environment: [:], file: file, app: nil)

        // Then: each source in its order, the variable trimmed.
        #expect(fromVariable == "ENVTEAM001")
        #expect(fromApp == DeveloperSettingValue(value: "APPTEAM001", source: .appSection("Example")))
        #expect(fromGeneral == DeveloperSettingValue(value: "GENTEAM001", source: .generalSection))
        #expect(withoutFacts == DeveloperSettingValue(value: "GENTEAM001", source: .generalSection))
    }

    @Test("Without a team anywhere the error names the file and the variable", arguments: [nil, "", "  "])
    func teamUnset(variable: String?) throws {
        // Given: no file, and DEVELOPMENT_TEAM absent or blank.
        var environment: [String: String] = [:]
        environment["DEVELOPMENT_TEAM"] = variable

        // When / Then: the signing team error.
        #expect(throws: SigningTeamError()) {
            try DeveloperConfig.team(environment: environment, file: nil, app: "Example")
        }
    }

    @Test("A blank value in the app's table counts as unset, so the next source serves")
    func blankIsUnset() throws {
        // Given: [app.Example] copyright_owner is blank; the app's manifest names an organisation.
        let file = try file()

        // When: the owner is resolved with and without the organisation name.
        let withName = DeveloperConfig.resolve(.copyrightOwner, environment: ["COPYRIGHT_OWNER": ""], file: file,
                                               app: "Example", organizationName: "App Org")
        let withoutName = DeveloperConfig.resolve(.copyrightOwner, environment: [:], file: file, app: "Example")

        // Then: the organisation name, else [general].
        #expect(withName == DeveloperSettingValue(value: "App Org", source: .organizationName))
        #expect(withoutName == DeveloperSettingValue(value: "General Owner", source: .generalSection))
    }

    @Test("A quoted app name finds its table, and escapes are decoded")
    func quotedName() throws {
        // Given / When: the owner of "My App" and the general notice.
        let file = try file()
        let owner = DeveloperConfig.resolve(.copyrightOwner, environment: [:], file: file, app: "My App")
        let notice = DeveloperConfig.resolve(.copyrightNotice, environment: [:], file: file, app: "My App")

        // Then: the quoted table's owner, and the notice with its quotes.
        #expect(owner == DeveloperSettingValue(value: "Quoted Owner", source: .appSection("My App")))
        #expect(notice?.value == "All rights \"reserved\".")
        #expect(DeveloperConfigSection.app("My App").description == "[app.\"My App\"]")
    }

    @Test("The release values are the variables, else [general]")
    func releaseValues() throws {
        // Given: the file.
        let file = try file()

        // When: resolved from the file alone and with the variables set.
        let identity = DeveloperConfig.resolve(.signIdentity, environment: [:], file: file, app: "Example")
        let profile = DeveloperConfig.resolve(.notaryProfile, environment: ["ARMADOR_NOTARY_PROFILE": "env-profile"],
                                              file: file, app: "Example")

        // Then: [general], then the variable.
        #expect(identity?.value == "Developer ID Application: Example Ltd (GENTEAM001)")
        #expect(identity?.source == .generalSection)
        #expect(profile == DeveloperSettingValue(value: "env-profile",
                                                 source: .environment("ARMADOR_NOTARY_PROFILE")))
    }

    @Test("The template is valid, holds every key empty, and resolves nothing")
    func template() throws {
        // Given / When: the template read as the file.
        let file = try DeveloperConfigFile(text: DeveloperConfigReport.template)

        // Then: every key of [general] present and blank, no app table, nothing resolved.
        #expect(file.values.keys.sorted { $0.description < $1.description } == [.general])
        #expect(Set(file.values[.general]?.keys.map(\.self) ?? []) == Set(DeveloperSetting.allCases))
        #expect(file.values[.general]?.values.allSatisfy(\.isEmpty) == true)
        for setting in DeveloperSetting.allCases {
            #expect(DeveloperConfig.resolve(setting, environment: [:], file: file, app: "Example") == nil)
        }
    }

    @Test("The report prints account-specific values as set, and every source")
    func report() throws {
        // Given: the file, a variable, and the app Example with an organisation name.
        let lines = try DeveloperConfigReport.lines(environment: ["COPYRIGHT_NOTICE": "Env notice."],
                                                    file: file(), app: "Example", organizationName: "App Org")

        // Then: one line per key; no team, identity or profile value printed.
        #expect(lines == [
            "team: set (app section, [app.Example])",
            "copyright_owner: App Org (the app's organizationName)",
            "copyright_notice: Env notice. (environment, COPYRIGHT_NOTICE)",
            "sign_identity: set (general section, [general])",
            "notary_profile: set (general section, [general])"
        ])
    }

    @Test("Without a file the report shows what is unset and the default notice")
    func reportWithoutFile() {
        // Given / When: no file, no facts.
        let lines = DeveloperConfigReport.lines(environment: [:], file: nil, app: nil, organizationName: nil)

        // Then: everything unset but the notice's default.
        #expect(lines == [
            "team: unset",
            "copyright_owner: unset",
            "copyright_notice: All rights reserved. (default)",
            "sign_identity: unset",
            "notary_profile: unset"
        ])
    }

    @Test("A table of the earlier template is refused with its replacement", arguments: [
        ("[signing]\nteam = \"A\"\n", "signing", "`team` in `[general]`"),
        ("# old\n\n[copyright]\nowner = \"A\"\n", "copyright", "`copyright_owner` and `copyright_notice`"),
        ("[organization]\n", "organization", "delete it"),
        ("[app_store_connect]\n", "app_store_connect", "delete it")
    ])
    func retired(text: String, table: String, replacement: String) throws {
        // Given: a file with an earlier table. When: it is read.
        // Then: the error names the table, its line and what replaces it.
        let error = #expect(throws: DeveloperConfigError.self) { try DeveloperConfigFile(text: text) }
        guard case let .retired(line, name, _) = error else {
            Issue.record("not a retired table: \(String(describing: error))")
            return
        }
        #expect(name == table)
        #expect(line == text.split(separator: "\n", omittingEmptySubsequences: false)
            .firstIndex { $0.hasPrefix("[") }.map { $0 + 1 })
        let message = try #require(error).message(file: "config.toml")
        #expect(message.hasPrefix("config.toml:\(line):") && message.contains("[\(table)]"))
        #expect(message.contains(replacement))
    }

    @Test("Anything outside the subset is refused with its line", arguments: [
        ("[general]\nteam = ABC\n", DeveloperConfigError.syntax(line: 2, text: "team = ABC")),
        ("[general]\nteam = 'ABC'\n", .syntax(line: 2, text: "team = 'ABC'")),
        ("[general.extra]\n", .syntax(line: 1, text: "[general.extra]")),
        ("[app.Example.extra]\n", .syntax(line: 1, text: "[app.Example.extra]")),
        ("[[general]]\n", .syntax(line: 1, text: "[[general]]")),
        ("[general]\nteam = \"A\" trailing\n", .syntax(line: 2, text: "team = \"A\" trailing")),
        ("[general]\nteam = \"A\\q\"\n", .syntax(line: 2, text: "team = \"A\\q\"")),
        ("[general]\nteam = \"unterminated\n", .syntax(line: 2, text: "team = \"unterminated")),
        ("[general]\nteam = \"A\"\nteam = \"B\"\n", .duplicate(line: 3, name: "[general] team")),
        ("[app.Example]\n[app.\"Example\"]\n", .duplicate(line: 2, name: "[app.Example]")),
        ("[general]\nteem = \"A\"\n", .unknown(line: 2, name: "[general] teem")),
        ("\n[colours]\nmain = \"red\"\n", .unknown(line: 2, name: "[colours]")),
        ("team = \"A\"\n", .outsideSection(line: 1, key: "team")),
        ("[app.Example]\nsign_identity = \"A\"\n",
         .generalOnly(line: 2, key: "sign_identity", section: "[app.Example]"))
    ])
    func refused(text: String, expected: DeveloperConfigError) {
        // Given: a file with one bad line. When: it is read.
        // Then: the error names that line.
        #expect(throws: expected) { try DeveloperConfigFile(text: text) }
        #expect(expected.message(file: "config.toml").hasPrefix("config.toml:"))
    }
}
