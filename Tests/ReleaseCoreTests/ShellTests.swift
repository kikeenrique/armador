//
//  ShellTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

/// `Shell.run` / `Shell.pipe` on swift-subprocess (TC-155) keep the contract of the `Process`-based
/// `Shell` they replaced — every case of its `ShellTests`, `ShellRunInputTests` and `ShellPipeTests` —
/// plus the cases the move to swift-subprocess puts at risk (path vs name, a missing program,
/// environment replacement, a large capture).
@Suite("Shell")
struct ShellTests {
    // MARK: run — capture and failure

    @Test("captures stdout of a successful command")
    func success() async throws {
        // Given / When: a command that prints a token.
        let output = try await Shell.run("echo", ["hello-shell"], echo: false)

        // Then: the capture holds it.
        #expect(output.contains("hello-shell"))
    }

    @Test("echoes the command line and still captures when echo is enabled")
    func echoesCommand() async throws {
        // Given / When: a command run with the default echo.
        let output = try await Shell.run("echo", ["with-echo"])

        // Then: the echo line goes to the log, not into the capture, and the capture is whole.
        #expect(output == "with-echo\n")
    }

    @Test("captures stdout ONLY when stderr is not merged (B4 P80)")
    func separatesStandardError() async throws {
        // Given / When: one command writing to both streams, captured merged and separated.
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
        // Given / When: a command that exits 1.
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
        // Given / When: a command that prints, then fails.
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
        // Given / When: `echo` named by its absolute path (a name with `/` cannot be a PATH lookup).
        let output = try await Shell.run("/bin/echo", ["by-path"], echo: false, stream: false)

        // Then: it ran.
        #expect(output == "by-path\n")
    }

    @Test("a program that does not exist throws CommandError with exit 127, as /usr/bin/env did")
    func missingExecutableIs127() async {
        // Given: a program name nothing on PATH answers to.
        let program = "armador-tc155-no-such-program"

        // When: it is run.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run(program, [], echo: false, stream: false)
        }

        // Then: callers see what `/usr/bin/env` gave them before TC-155 — a CommandError, exit 127,
        // naming the program, with the reason in the output.
        #expect(error?.exitCode == 127)
        #expect(error?.executable == program)
        #expect(error?.output.contains(program) == true)
    }

    @Test("an absolute path that does not exist is exit 127 too")
    func missingPathIs127() async {
        // Given / When: a path to nothing.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("/nonexistent/armador-tc155", [], echo: false, stream: false)
        }

        // Then: the same not-found status as a missing name.
        #expect(error?.exitCode == 127)
    }

    @Test("environment is MERGED over this process's environment")
    func environmentMerges() async throws {
        // Given: one added variable; HOME is inherited by every test process.
        // When: the child prints both.
        let output = try await Shell.run("sh",
                                         ["-c", "echo \"m=${ARMADOR_TC155_MARKER-unset} h=${HOME:+set}\""],
                                         environment: ["ARMADOR_TC155_MARKER": "merged"],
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
        // Given / When: two lines piped into a filter for the second.
        let output = try await Shell.pipe("printf", ["one\\ntwo\\n"], into: "grep", ["two"], echo: false)

        // Then: only the consumer's output comes back.
        #expect(output == "two\n")
    }

    @Test("the producer's stderr is merged into the consumer's stdin")
    func producerStandardErrorIsPiped() async throws {
        // Given / When: a producer that writes only to stderr, into a consumer that counts lines.
        let output = try await Shell.pipe("sh", ["-c", "echo to-stderr 1>&2"], into: "cat", [], echo: false)

        // Then: the consumer received it (2>&1 on the producer).
        #expect(output == "to-stderr\n")
    }

    @Test("a producer environment REPLACES the producer's environment — a dropped key is absent (TC-103)")
    func producerEnvironmentDropsKeys() async throws {
        // Given: this process's environment with GITHUB_ACTIONS forced on, then GITHUB_ACTIONS and HOME
        // removed — the build path's shape. HOME is set in every test process, so its absence proves
        // the producer did not inherit this process's environment; GITHUB_ACTIONS proves it on CI too.
        let current = ProcessInfo.processInfo.environment.merging(["GITHUB_ACTIONS": "true"]) { _, new in new }
        let producerEnvironment = EnvironmentVariables.removing(["GITHUB_ACTIONS", "HOME"], from: current)

        // When: the producer prints both, and the consumer prints its own HOME after draining.
        let output = try await Shell.pipe("sh",
                                          ["-c", "echo \"p=${GITHUB_ACTIONS-unset} ph=${HOME-unset}\""],
                                          into: "sh",
                                          ["-c", "cat; echo \"ch=${HOME:+set}\""],
                                          producerEnvironment: producerEnvironment,
                                          echo: false)

        // Then: the producer lacked both keys; the consumer still inherited this process's environment.
        #expect(output == "p=unset ph=unset\nch=set\n")
    }

    @Test("a producer environment leaves the consumer's alone")
    func producerEnvironmentIsProducerOnly() async throws {
        // Given: an environment for the producer that names a marker variable.
        let producerEnvironment = ["PATH": "/usr/bin:/bin", "ARMADOR_PIPE_MARKER": "producer"]

        // When: the producer echoes its value into a consumer that prints its own.
        let output = try await Shell.pipe("sh",
                                          ["-c", "echo \"p=${ARMADOR_PIPE_MARKER-unset}\""],
                                          into: "sh",
                                          ["-c", "cat; echo \"c=${ARMADOR_PIPE_MARKER-unset}\""],
                                          producerEnvironment: producerEnvironment,
                                          echo: false)

        // Then: the producer saw the given environment and the consumer inherited this process's.
        #expect(output == "p=producer\nc=unset\n")
    }

    @Test("a failing producer throws (pipefail), naming the producer, though the consumer succeeded")
    func producerFailureThrows() async {
        // Given / When: a producer that exits 1 into a consumer that exits 0.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("false", [], into: "cat", [], echo: false)
        }

        // Then: the pipe's error is the producer's.
        #expect(error?.executable == "false")
        #expect(error?.exitCode == 1)
    }

    @Test("pipefail: when both fail, the producer's failure is the one reported")
    func producerFailureIsReportedFirst() async {
        // Given / When: a producer exiting 3 into a consumer that drains and exits 4.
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
        // Given / When: a clean producer into a consumer that drains stdin, then exits 1.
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
        // Given / When: a producer nothing on PATH answers to.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("armador-tc155-no-such-program", [], into: "cat", [], echo: false)
        }

        // Then: the pipe returned (the consumer saw end-of-file) and named the producer with 127.
        #expect(error?.executable == "armador-tc155-no-such-program")
        #expect(error?.exitCode == 127)
    }

    @Test("a missing consumer throws and does not hang the producer", .timeLimit(.minutes(1)))
    func missingConsumer() async {
        // Given / When: a consumer nothing on PATH answers to.
        // Then: the pipe returns with a CommandError (the producer may be reported first, SIGPIPEd).
        await #expect(throws: CommandError.self) {
            try await Shell.pipe("printf", ["x"], into: "armador-tc155-no-such-program", [], echo: false)
        }
    }
}
