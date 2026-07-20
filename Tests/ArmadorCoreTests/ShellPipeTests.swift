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
        let output = try Shell.pipe("printf", ["one\\ntwo\\n"], into: "grep", ["two"], echo: false)
        #expect(output == "two\n")
    }

    @Test("a failing producer throws (pipefail), naming the producer")
    func producerFailureThrows() {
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
        #expect {
            try Shell.pipe("printf", ["x"], into: "sh", ["-c", "cat > /dev/null; exit 1"], echo: false)
        } throws: { error in
            (error as? CommandError)?.executable == "sh"
        }
    }
}
