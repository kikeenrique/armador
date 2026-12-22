//
//  ShellBrokenPipeTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// What happens on each side when the reader of a pipe goes away (specs/build-and-commands.md
/// § armador's `Shell`): this process reports it, and a child is still ended by SIGPIPE.
@Suite("Shell, when a reader goes away")
struct ShellBrokenPipeTests {
    /// Admits every line: what makes `Shell` read a producer to its end, or feed a file itself.
    private struct EveryLine: ShellLineFilter {
        mutating func admits(_: String) -> Bool {
            true
        }
    }

    /// As armador's `main()` does. The setting is the whole test process's, and harmless to the other
    /// suites; without it a failure here would be the end of the test run.
    init() {
        BrokenPipe.failsTheWrite()
    }

    // MARK: pipe

    @Test("a consumer that closes its input and stays alive ends the producer, not this process",
          .timeLimit(.minutes(1)))
    func closedInputEndsTheProducer() async {
        // Given: a consumer that closes its input and lives on for a second, and a producer that never
        // stops printing by itself.
        // When: they are piped without a line filter.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("yes", [], into: "sh", ["-c", "exec <&-; sleep 1; echo alive"], echo: false)
        }

        // Then: SIGPIPE ends the producer, as in a shell pipe, and the consumer ran to its own end.
        #expect(error?.executable == "yes")
        #expect(error?.exitCode == SIGPIPE)
        #expect(error?.output == "alive\n")
    }

    @Test("a consumer that closes its input and exits 0 is an error that names it, though the producer succeeded",
          .timeLimit(.minutes(1)))
    func closedInputIsTheConsumersError() async throws {
        // Given: a producer that prints far more than a pipe holds and exits 0, read to its end because of
        // the line filter, and a consumer that closes its input, lives on and exits 0.
        // When: they are piped.
        let thrown = await #expect(throws: CommandError.self) {
            try await Shell.pipe("sh",
                                 ["-c", "yes | head -n 500000"],
                                 into: "sh",
                                 ["-c", "exec <&-; sleep 1; echo alive"],
                                 lineFilter: EveryLine(),
                                 echo: false)
        }

        // Then: the consumer is named, with what it did, a code that is not 0, and its output.
        let error = try #require(thrown)
        #expect(error.arguments == ["-c", "exec <&-; sleep 1; echo alive"])
        #expect(error.closedInputEarly)
        #expect(error.exitCode == SIGPIPE)
        #expect(error.output == "alive\n")
        #expect(error.description.contains("closed its input before the end"))
    }

    @Test("a consumer that closes its input and then fails is reported with its own exit code",
          .timeLimit(.minutes(1)))
    func closedInputKeepsTheConsumersExitCode() async throws {
        // Given: the same producer, and a consumer that closes its input, lives on and exits 4.
        // When: they are piped.
        let thrown = await #expect(throws: CommandError.self) {
            try await Shell.pipe("sh",
                                 ["-c", "yes | head -n 500000"],
                                 into: "sh",
                                 ["-c", "exec <&-; sleep 1; exit 4"],
                                 lineFilter: EveryLine(),
                                 echo: false)
        }

        // Then: the exit code is the consumer's.
        let error = try #require(thrown)
        #expect(error.arguments == ["-c", "exec <&-; sleep 1; exit 4"])
        #expect(error.exitCode == 4)
        #expect(!error.closedInputEarly)
    }

    @Test("a consumer that cannot be launched ends a producer that never stops", .timeLimit(.minutes(1)))
    func missingConsumerEndsTheProducer() async {
        // Given/When: an endless producer into a program nothing on PATH answers to.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("yes", [], into: "armador-test-no-such-program", [], echo: false)
        }

        // Then: the pipe returns, with the producer ended by SIGPIPE.
        #expect(error?.executable == "yes")
        #expect(error?.exitCode == SIGPIPE)
    }

    // MARK: run

    @Test("a command that closes the filtered input it is fed is judged by its exit code",
          .timeLimit(.minutes(1)))
    func runKeepsTheExitCodeOnAClosedInput() async throws {
        // Given: a file far larger than a pipe holds.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("shell-input-\(UUID().uuidString)")
        try Data(String(repeating: "a line of input\n", count: 100_000).utf8).write(to: file)
        defer {
            try? FileManager.default.removeItem(at: file)
        }

        // When: a command that closes its input and succeeds is fed the file's lines.
        let output = try await Shell.run("sh",
                                         ["-c", "exec <&-; sleep 1; echo alive"],
                                         echo: false,
                                         stream: false,
                                         input: file,
                                         inputLineFilter: EveryLine())

        // Then: it is a success with its output, as when the file itself is its input.
        #expect(output == "alive\n")
    }

    @Test("a child does not inherit the ignored signal: SIGPIPE still ends it")
    func childKeepsTheDefaultDisposition() async {
        // Given/When: a child that sends itself SIGPIPE, and says so if that did not end it.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("sh", ["-c", "kill -PIPE $$; echo survived"], echo: false, stream: false)
        }

        // Then: the signal ended it.
        #expect(error?.exitCode == SIGPIPE)
        #expect(error?.output.isEmpty == true)
    }

    // MARK: this process's own output

    @Test("text for a stream whose reader has gone is dropped")
    func writeToAClosedPipeIsDropped() throws {
        // Given: a pipe nobody reads any more.
        let pipe = Pipe()
        try pipe.fileHandleForReading.close()

        // When/Then: writing to it, more than once, returns; the test process is still here to say so.
        for _ in 1 ... 3 {
            ArmadorLogStream.write(Data("a line\n".utf8), to: pipe.fileHandleForWriting)
        }
    }
}
