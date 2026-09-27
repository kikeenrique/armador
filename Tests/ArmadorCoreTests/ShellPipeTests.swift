//
//  ShellPipeTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore
import Testing

@Suite("Shell.pipe")
struct ShellPipeTests {
    @Test("pipes the first command's output into the second and returns the result")
    func pipes() throws {
        // Given / When: two lines piped into a filter for the second.
        let output = try Shell.pipe("printf", ["one\\ntwo\\n"], into: "grep", ["two"], echo: false)
        // Then: only the consumer's output comes back.
        #expect(output == "two\n")
    }

    @Test("a producer environment replaces the producer's environment and leaves the consumer's alone")
    func producerEnvironmentIsProducerOnly() throws {
        // Given: an environment for the producer that names a marker variable, and a consumer that
        // prints the same variable after draining the producer's output.
        let producerEnvironment = ["PATH": "/usr/bin:/bin", "ARMADOR_PIPE_MARKER": "producer"]

        // When: the producer echoes its value into a consumer that prints its own.
        let output = try Shell.pipe("sh",
                                    ["-c", "echo \"p=${ARMADOR_PIPE_MARKER-unset}\""],
                                    into: "sh",
                                    ["-c", "cat; echo \"c=${ARMADOR_PIPE_MARKER-unset}\""],
                                    producerEnvironment: producerEnvironment,
                                    echo: false)

        // Then: the producer saw the given environment and the consumer inherited this process's.
        #expect(output == "p=producer\nc=unset\n")
    }

    @Test("a failing producer throws (pipefail), naming the producer")
    func producerFailureThrows() {
        // Given / When / Then: a producer that exits 1 makes the pipe throw its CommandError.
        #expect {
            try Shell.pipe("false", [], into: "cat", [], echo: false)
        } throws: { error in
            (error as? CommandError)?.executable == "false"
        }
    }

    @Test("a failing consumer throws, naming the consumer")
    func consumerFailureThrows() {
        // The consumer drains stdin before failing so the producer always exits cleanly first —
        // a consumer that dies without reading (e.g. `false`) can SIGPIPE the producer instead.
        // Given / When / Then: that consumer's exit 1 makes the pipe throw, naming it.
        #expect {
            try Shell.pipe("printf", ["x"], into: "sh", ["-c", "cat > /dev/null; exit 1"], echo: false)
        } throws: { error in
            (error as? CommandError)?.executable == "sh"
        }
    }
}
