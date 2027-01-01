//
//  CommandEchoRedactionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The `→ <command>` echo and a failed command's description show no signing team, no App Store
//  Connect key value and no home folder, while the program still receives every argument as given
//  (`specs/build-and-commands.md` § armador's `Shell`).
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("CommandEchoRedaction")
struct CommandEchoRedactionTests {
    private static let team = "ABCDE12345"
    private static let home = "/Users/" + "example"

    /// An archive whose workspace and archive both sit under the home folder, as on a developer's Mac.
    private static let invocation = ArchiveInvocation(
        scheme: "ExampleApp",
        destination: "generic/platform=iOS",
        workspace: URL(fileURLWithPath: "\(home)/Developer/ExampleApp/ExampleApp.xcworkspace"),
        archivePath: URL(fileURLWithPath: "\(home)/Library/Developer/Xcode/Archives/ExampleApp.xcarchive"),
        teamID: team,
        build: "2610141200",
        marketing: "1.0.100"
    )

    @Test("an archive's echoed line holds no team value and no home path; its arguments keep both")
    func archiveLine() {
        // Given: the default route's archive command.
        let command = XcodebuildRoute.archiveDefault.archiveCommand(for: Self.invocation)

        // When: it is shown as the echo shows it.
        let line = CommandEchoRedaction.line(command.program, command.arguments, home: Self.home)

        // Then: the team reads as redacted and the paths start at `~`; the launched argv is untouched.
        #expect(!line.contains(Self.team))
        #expect(!line.contains(Self.home))
        #expect(line.contains("DEVELOPMENT_TEAM=[REDACTED]"))
        #expect(line.contains("-workspace ~/Developer/ExampleApp/ExampleApp.xcworkspace"))
        #expect(line.contains("-archivePath ~/Library/Developer/Xcode/Archives/ExampleApp.xcarchive"))
        #expect(command.arguments.contains("DEVELOPMENT_TEAM=\(Self.team)"))
        #expect(command.arguments.contains("\(Self.home)/Developer/ExampleApp/ExampleApp.xcworkspace"))
    }

    @Test("the team as a substring of another value, or under another setting's name, is shown as given")
    func substringsStay() {
        // Given: arguments that contain the team's characters without assigning the team setting.
        let arguments = ["-scheme", "\(Self.team)App", "MY_DEVELOPMENT_TEAM=\(Self.team)", "OTHER=\(Self.team)"]

        // When: they are shown.
        let shown = CommandEchoRedaction.redacted(arguments, home: Self.home)

        // Then: nothing changes, because only a whole `DEVELOPMENT_TEAM` name is redacted.
        #expect(shown == arguments)
    }

    @Test("TUIST_DEVELOPMENT_TEAM and the altool key options lose their values, not their names")
    func otherAccountValues() {
        // Given: the other account values a command line can carry.
        let arguments = [
            "TUIST_DEVELOPMENT_TEAM=\(Self.team)",
            "--api-key",
            "KEY123",
            "--api-issuer",
            "issuer-id",
            "--output-format",
            "json"
        ]

        // When: they are shown.
        let shown = CommandEchoRedaction.redacted(arguments, home: Self.home)

        // Then: each value reads as redacted, and the arguments around them stay.
        #expect(shown == [
            "TUIST_DEVELOPMENT_TEAM=[REDACTED]",
            "--api-key",
            "[REDACTED]",
            "--api-issuer",
            "[REDACTED]",
            "--output-format",
            "json"
        ])
    }

    @Test("the path of the key file, whose name holds the key's id, loses its value after --p8-file-path")
    func keyFilePath() {
        // Given: altool's arguments with the key file, whose name is the key's id.
        let arguments = ["--upload-package", "App.ipa", "--p8-file-path", "\(Self.home)/keys/AuthKey_KEY123.p8", "--type", "ios"]

        // When: they are shown.
        let line = CommandEchoRedaction.line("xcrun", ["altool"] + arguments, home: Self.home)

        // Then: the option stays and its value is redacted, so the key's id is not in the line.
        #expect(line == "xcrun altool --upload-package App.ipa --p8-file-path [REDACTED] --type ios")
        #expect(!line.contains("KEY123"))
    }

    @Test("only a home folder that starts a path becomes ~", arguments: [
        ("\(home)", "~"),
        ("\(home)/a", "~/a"),
        ("PATH=\(home)/bin:\(home)/sbin", "PATH=~/bin:~/sbin"),
        ("\(home)2/a", "\(home)2/a"),
        ("/private\(home)/a", "/private\(home)/a")
    ])
    func homeBoundaries(text: String, expected: String) {
        // Given: a text holding the home folder at a path start or inside another path.
        // When: the home folder is abbreviated.
        let shown = CommandEchoRedaction.abbreviatingHome(in: text, home: Self.home)

        // Then: only the occurrences that start a path and end the folder change.
        #expect(shown == expected)
    }

    @Test("no home, an empty one or the root abbreviates nothing", arguments: [nil, "", "/"])
    func noHome(home: String?) {
        // Given: a path and a home that names no real folder.
        let text = "\(Self.home)/a"

        // When/Then: the path is shown as given.
        #expect(CommandEchoRedaction.abbreviatingHome(in: text, home: home) == text)
    }

    @Test("a failed command's description is redacted like the echo; its arguments are not")
    func commandErrorDescription() {
        // Given: a failed archive command.
        let command = XcodebuildRoute.archiveDefault.archiveCommand(for: Self.invocation)
        let error = CommandError(executable: command.program, arguments: command.arguments, exitCode: 65, output: "")

        // When: the description is read.
        let description = error.description

        // Then: the team is redacted in the text, and kept in the arguments.
        #expect(!description.contains(Self.team))
        #expect(description.contains("DEVELOPMENT_TEAM=[REDACTED]"))
        #expect(error.arguments.contains("DEVELOPMENT_TEAM=\(Self.team)"))
    }
}
