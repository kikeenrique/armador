//
//  ShellTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("Shell")
struct ShellTests {
    @Test("captures stdout of a successful command")
    func success() throws {
        let output = try Shell.run("echo", ["hello-shell"], echo: false)
        #expect(output.contains("hello-shell"))
    }

    @Test("echoes the command line to stderr when echo is enabled")
    func echoesCommand() throws {
        let output = try Shell.run("echo", ["with-echo"])
        #expect(output.contains("with-echo"))
    }

    @Test("captures stdout ONLY when stderr is not merged (B4 P80)")
    func separatesStandardError() throws {
        // Given/When: a command that writes to both streams. `sh -c` is the portable way to have one
        // process do that; `log show`'s "Filtering the log data using …" banner is the real case.
        let merged = try Shell.run("sh", ["-c", "echo out; echo err 1>&2"], echo: false, stream: false)
        let separated = try Shell.run("sh",
                                      ["-c", "echo out; echo err 1>&2"],
                                      echo: false,
                                      stream: false,
                                      mergeStandardError: false)

        // Then: the default still captures both — every other caller reads the command's own error
        // text — while the separated capture holds exactly the data the caller means to write out.
        #expect(merged.contains("out"))
        #expect(merged.contains("err"))
        #expect(separated.contains("out"))
        #expect(!separated.contains("err"), "a banner on stderr must not land in the archive")
    }

    @Test("throws CommandError on a non-zero exit")
    func failure() {
        #expect(throws: CommandError.self) {
            try Shell.run("false", [], echo: false)
        }
    }

    @Test("CommandError reports the executable and a non-zero exit code")
    func errorDetails() {
        do {
            _ = try Shell.run("false", [], echo: false)
            Issue.record("expected `false` to throw")
        } catch let error as CommandError {
            #expect(error.executable == "false")
            #expect(error.exitCode != 0)
            #expect(error.description.contains("false"))
        } catch {
            Issue.record("unexpected error type: \(error)")
        }
    }
}
