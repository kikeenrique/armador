//
//  ShellRunInputTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore
import Testing

@Suite("Shell.run input")
struct ShellRunInputTests {
    @Test("A file passed as input is the command's stdin, and the output is returned without streaming")
    func feedsFileToStandardInput() throws {
        // Given: a file with two lines.
        let file = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("shell-run-input-\(UUID().uuidString).txt")
        try Data("one\ntwo\n".utf8).write(to: file)
        defer {
            try? FileManager.default.removeItem(at: file)
        }

        // When: a command that reads stdin is run with it as input.
        let output = try Shell.run("grep", ["two"], echo: false, stream: false, input: file)

        // Then: the command read the file.
        #expect(output == "two\n")
    }
}
