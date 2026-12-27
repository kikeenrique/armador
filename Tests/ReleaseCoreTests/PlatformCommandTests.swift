//
//  PlatformCommandTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore
import Testing

@Suite("PlatformCommand — the platforms each command takes, in its help and in the commands page")
struct PlatformCommandTests {
    /// The rows of the commands page's platform table: each command a row names, as typed, with the cell
    /// of each platform. Read from this file's own path, so the page of the source tree is judged.
    private static func pageRows() throws -> [String: [Platform: String]] {
        let page = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ReleaseCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // the package root
            .appendingPathComponent("documentation/reference/commands.md")
        let lines = try String(contentsOf: page, encoding: .utf8).components(separatedBy: "\n")
        let header = "| Command | " + Platform.allCases.map { "`\($0.rawValue)`" }.joined(separator: " | ") + " |"
        let start = try #require(lines.firstIndex(of: header), "the page must keep the table's header")
        var rows: [String: [Platform: String]] = [:]
        for line in lines[(start + 2)...].prefix(while: { $0.hasPrefix("|") }) {
            let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            try #require(cells.count == Platform.allCases.count + 1, "\(line)")
            for name in cells[0].components(separatedBy: ", ") {
                rows[name.trimmingCharacters(in: CharacterSet(charactersIn: "`"))]
                    = Dictionary(uniqueKeysWithValues: zip(Platform.allCases, cells.dropFirst()))
            }
        }
        return rows
    }

    @Test("the commands page's table gives each command the platforms the code does", arguments: PlatformCommand.allCases)
    func pageAgrees(command: PlatformCommand) throws {
        // Given: the command's row on the page.
        let row = try #require(Self.pageRows()[command.rawValue], "\(command.rawValue) has no row")

        // When: the platforms the row does not refuse are read; "nothing to do" is an accepted platform.
        let taken = Platform.allCases.filter { row[$0] != "refused" }

        // Then: they are the ones the code takes.
        #expect(taken == command.platforms)
    }

    @Test("a command's help lists the platforms it takes and no other", arguments: [
        (PlatformCommand.build, "P: ios | macos | visionos | watchos | tvos."),
        (.simErase, "P: ios | visionos | watchos | tvos."),
        (.shot, "P: ios | visionos | tvos."),
        (.simLogs, "P: ios | macos | visionos | tvos."),
        (.archive, "P: ios | macos | visionos | tvos.")
    ])
    func help(command: PlatformCommand, text: String) {
        // Given/When/Then: the purpose, the list, and a note after it only when there is one.
        #expect(command.argumentHelp("P") == text)
        #expect(command.argumentHelp("P", note: "N.") == text + " N.")
    }

    @Test("a name that is no platform is refused with the command's own list")
    func unknownName() {
        // Given/When: a word that names no platform, typed for a command that refuses one.
        let error = #expect(throws: PlatformArgumentError.self) {
            try PlatformCommand.crashes.platform(named: "android")
        }

        // Then: the message lists what that command takes.
        #expect(error?.description == "crashes takes ios, macos, visionos, tvos")
    }

    @Test("a platform the command refuses is still read, so the command can say why")
    func refusedName() throws {
        // Given/When/Then: watchOS typed for `run`, which refuses it with a reason of its own.
        #expect(try PlatformCommand.run.platform(named: "watchos") == .watchOS)
        #expect(!PlatformCommand.run.takes(.watchOS))
    }
}
