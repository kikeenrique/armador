//
//  ShellTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// The contract of `Shell.run` / `Shell.pipe` (specs/build-and-commands.md § armador's `Shell`),
/// including what swift-subprocess makes easy to get wrong: path vs name, a missing program,
/// environment merging, a large capture.
@Suite("Shell")
struct ShellTests {
    // MARK: run — capture and failure

    @Test("captures stdout of a successful command")
    func success() async throws {
        // Given/When: a command that prints a token.
        let output = try await Shell.run("echo", ["hello-shell"], echo: false)

        // Then: the capture holds it.
        #expect(output.contains("hello-shell"))
    }

    @Test("echoes the command line and still captures when echo is enabled")
    func echoesCommand() async throws {
        // Given/When: a command run with the default echo.
        let output = try await Shell.run("echo", ["with-echo"])

        // Then: the echo line goes to the log, not into the capture, and the capture is whole.
        #expect(output == "with-echo\n")
    }

    @Test("captures stdout ONLY when stderr is not merged")
    func separatesStandardError() async throws {
        // Given/When: one command writing to both streams, captured merged and separated.
        let merged = try await Shell.run("sh", ["-c", "echo out; echo err 1>&2"], echo: false, stream: false)
        let separated = try await Shell.run("sh",
                                            ["-c", "echo out; echo err 1>&2"],
                                            echo: false,
                                            stream: false,
                                            mergeStandardError: false)

        // Then: merged holds both; separated holds stdout only (stderr is passed through).
        #expect(merged.contains("out"))
        #expect(merged.contains("err"))
        #expect(separated == "out\n", "a banner on stderr must not land in the archive")
    }

    @Test("throws CommandError reporting the executable and a non-zero exit code")
    func failure() async {
        // Given/When: a command that exits 1.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("false", [], echo: false)
        }

        // Then: the error names it and carries its exit code.
        #expect(error?.executable == "false")
        #expect(error?.exitCode == 1)
        #expect(error?.description.contains("false") == true)
        #expect(error?.timedOutAfter == nil)
    }

    @Test("a non-zero exit keeps the output the command printed in the error")
    func failureKeepsOutput() async {
        // Given/When: a command that prints, then fails.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("sh", ["-c", "echo said-this; exit 3"], echo: false, stream: false)
        }

        // Then: the exit code and the printed text both reach the caller.
        #expect(error?.exitCode == 3)
        #expect(error?.output == "said-this\n")
    }

    // MARK: run — executable, environment, input

    @Test("an absolute path runs that file, not a PATH lookup")
    func absolutePathRuns() async throws {
        // Given/When: `echo` named by its absolute path (a name with `/` cannot be a PATH lookup).
        let output = try await Shell.run("/bin/echo", ["by-path"], echo: false, stream: false)

        // Then: it ran.
        #expect(output == "by-path\n")
    }

    @Test("a program that does not exist throws CommandError with exit 127, as /usr/bin/env did")
    func missingExecutableIs127() async {
        // Given: a program name nothing on PATH answers to.
        let program = "armador-test-no-such-program"

        // When: it is run.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run(program, [], echo: false, stream: false)
        }

        // Then: a CommandError with a shell's not-found status, 127, naming the program, with the
        // reason in the output.
        #expect(error?.exitCode == 127)
        #expect(error?.executable == program)
        #expect(error?.output.contains(program) == true)
    }

    @Test("an absolute path that does not exist is exit 127 too")
    func missingPathIs127() async {
        // Given/When: a path to nothing.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("/nonexistent/armador-test", [], echo: false, stream: false)
        }

        // Then: the same not-found status as a missing name.
        #expect(error?.exitCode == 127)
    }

    @Test("environment is MERGED over this process's environment")
    func environmentMerges() async throws {
        // Given: one added variable; HOME is inherited by every test process.
        // When: the child prints both.
        let output = try await Shell.run("sh",
                                         ["-c", "echo \"m=${ARMADOR_TEST_MARKER-unset} h=${HOME:+set}\""],
                                         environment: ["ARMADOR_TEST_MARKER": "merged"],
                                         echo: false,
                                         stream: false)

        // Then: the child sees the addition AND the inherited variable.
        #expect(output == "m=merged h=set\n")
    }

    @Test("a file passed as input is the command's stdin")
    func feedsFileToStandardInput() async throws {
        // Given: a file with two lines.
        let file = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("shell-async-input-\(UUID().uuidString).txt")
        try Data("one\ntwo\n".utf8).write(to: file)
        defer {
            try? FileManager.default.removeItem(at: file)
        }

        // When: a command that reads stdin is run with it as input.
        let output = try await Shell.run("grep", ["two"], echo: false, stream: false, input: file)

        // Then: the command read the file.
        #expect(output == "two\n")
    }

    @Test("a large output (several MB) is captured whole, with no limit error")
    func largeOutputIsCapturedWhole() async throws {
        // Given: a command printing 8 MB — far past swift-subprocess's collected-output limits.
        let size = 8 * 1024 * 1024

        // When: it runs without streaming.
        let output = try await Shell.run("sh",
                                         ["-c", "head -c \(size) /dev/zero | tr '\\0' 'a'"],
                                         echo: false,
                                         stream: false)

        // Then: every byte arrived.
        #expect(output.utf8.count == size)
        #expect(output.utf8.allSatisfy { $0 == UInt8(ascii: "a") })
    }

    // MARK: pipe

    @Test("pipes the first command's output into the second and returns the result")
    func pipes() async throws {
        // Given/When: two lines piped into a filter for the second.
        let output = try await Shell.pipe("printf", ["one\\ntwo\\n"], into: "grep", ["two"], echo: false)

        // Then: only the consumer's output comes back.
        #expect(output == "two\n")
    }

    @Test("the producer's stderr is merged into the consumer's stdin")
    func producerStandardErrorIsPiped() async throws {
        // Given/When: a producer that writes only to stderr, into a consumer that counts lines.
        let output = try await Shell.pipe("sh", ["-c", "echo to-stderr 1>&2"], into: "cat", [], echo: false)

        // Then: the consumer received it (2>&1 on the producer).
        #expect(output == "to-stderr\n")
    }

    @Test("both ends of a pipe inherit this process's environment")
    func pipeInheritsEnvironment() async throws {
        // Given: HOME, which is set in every test process — so a child that sees it inherited this
        // process's environment (as `GITHUB_ACTIONS` must reach Tuist on a build).
        #expect(ProcessInfo.processInfo.environment["HOME"] != nil, "the test needs HOME set")

        // When: the producer reports HOME into a consumer that drains it and reports its own.
        let output = try await Shell.pipe("sh",
                                          ["-c", "echo \"p=${HOME:+set}\""],
                                          into: "sh",
                                          ["-c", "cat; echo \"c=${HOME:+set}\""],
                                          echo: false)

        // Then: both children saw it.
        #expect(output == "p=set\nc=set\n")
    }

    @Test("a failing producer throws (pipefail), naming the producer, though the consumer succeeded")
    func producerFailureThrows() async {
        // Given/When: a producer that exits 1 into a consumer that exits 0.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("false", [], into: "cat", [], echo: false)
        }

        // Then: the pipe's error is the producer's.
        #expect(error?.executable == "false")
        #expect(error?.exitCode == 1)
    }

    @Test("pipefail: when both fail, the producer's failure is the one reported")
    func producerFailureIsReportedFirst() async {
        // Given/When: a producer exiting 3 into a consumer that drains and exits 4.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("sh", ["-c", "echo p; exit 3"], into: "sh", ["-c", "cat; exit 4"], echo: false)
        }

        // Then: the producer is named, with its own exit code and the consumer's output.
        #expect(error?.executable == "sh")
        #expect(error?.arguments == ["-c", "echo p; exit 3"])
        #expect(error?.exitCode == 3)
        #expect(error?.output == "p\n")
    }

    @Test("a failing consumer throws, naming the consumer")
    func consumerFailureThrows() async {
        // Given/When: a clean producer into a consumer that drains stdin, then exits 1.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("printf", ["x"], into: "sh", ["-c", "cat > /dev/null; exit 1"], echo: false)
        }

        // Then: the consumer is the one named.
        #expect(error?.executable == "sh")
        #expect(error?.exitCode == 1)
    }

    @Test("a missing producer is exit 127 for the producer and does not hang the consumer",
          .timeLimit(.minutes(1)))
    func missingProducer() async {
        // Given/When: a producer nothing on PATH answers to.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("armador-test-no-such-program", [], into: "cat", [], echo: false)
        }

        // Then: the pipe returned (the consumer saw end-of-file) and named the producer with 127.
        #expect(error?.executable == "armador-test-no-such-program")
        #expect(error?.exitCode == 127)
    }

    @Test("a missing consumer throws and does not hang the producer", .timeLimit(.minutes(1)))
    func missingConsumer() async {
        // Given/When: a consumer nothing on PATH answers to.
        // Then: the pipe returns with a CommandError (the producer may be reported first, SIGPIPEd).
        await #expect(throws: CommandError.self) {
            try await Shell.pipe("printf", ["x"], into: "armador-test-no-such-program", [], echo: false)
        }
    }

    @Test("a process the producer leaves behind, still holding its output, does not keep the pipe waiting",
          .timeLimit(.minutes(1)))
    func leftoverProcessDoesNotHoldThePipe() async throws {
        // Given: a producer that starts a child which inherits its output and outlives it by seconds,
        // prints that child's process id, and exits 70.
        let script = "sleep 5 & echo $!; exit 70"

        // When: it is piped into a consumer that reads to end-of-file.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("sh", ["-c", script], into: "cat", [], echo: false)
        }

        // Then: the producer's exit code and line are reported while the child still runs. The signal that
        // checks it is alive also ends it, so the test leaves no process behind.
        #expect(error?.exitCode == 70)
        let output = try #require(error?.output)
        let leftover = try #require(pid_t(output.trimmingCharacters(in: .whitespacesAndNewlines)))
        #expect(kill(leftover, SIGKILL) == 0, "the pipe returned only after the leftover process had ended")
    }

    @Test("without a line filter every byte reaches the consumer unchanged")
    func pipeKeepsEveryByte() async throws {
        // Given: a file with many lines, a line longer than any read buffer, bytes that are not UTF-8, a
        // CRLF line and a last line without a newline.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("shell-pipe-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let source = folder.appendingPathComponent("source")
        let copy = folder.appendingPathComponent("copy")
        var contents = Data((1 ... 50000).map { "line \($0) of a long log\n" }.joined().utf8)
        contents.append(Data(repeating: UInt8(ascii: "a"), count: 300_000))
        contents.append(contentsOf: [0x0A, 0xFF, 0x00, 0xFE, 0x0A])
        contents.append(Data("crlf\r\n\nno newline at the end".utf8))
        try contents.write(to: source)

        // When: it is piped into a consumer that saves what it reads and prints nothing.
        try await Shell.pipe("cat", [source.path], into: "sh", ["-c", "cat > \"$1\"", "sh", copy.path], echo: false)

        // Then: the copy is the source, byte for byte.
        #expect(try Data(contentsOf: copy) == contents)
    }

    @Test("a consumer that has exited ends a producer that still prints, as a shell pipe does",
          .timeLimit(.minutes(1)))
    func consumerExitEndsTheProducer() async {
        // Given: a consumer that exits at once, and a producer that starts printing later and never stops
        // by itself (`exec`, so the signal that ends it is the producer's own status).
        // When: they are piped without a line filter.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("sh", ["-c", "sleep 1; exec yes"], into: "sh", ["-c", "exit 4"], echo: false)
        }

        // Then: the producer is ended by SIGPIPE, and its failure is the one reported.
        #expect(error?.arguments == ["-c", "sleep 1; exec yes"])
        #expect(error?.exitCode == SIGPIPE)
    }
}
