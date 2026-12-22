//
//  XcodebuildRouteTestLineTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `XcodebuildRoute.teeTestLine` — the one place `armador test` runs `<program> … 2>&1 | tee <raw log>`. On
//  the via-tuist route every line goes through `PresignedURLRedactingFilter` before `tee`, so the console
//  copy (`tee`'s stdout, which `Shell.pipe` echoes to stderr and returns) and the saved raw log both carry
//  a presigned URL with its signature, credential and token values redacted. Every other line, and every
//  line on the direct route, passes byte for byte. A stand-in producer (`printf`) prints the lines a Tuist
//  `--verbose` run would; the presigned line has the shape `PresignedURLRedactionTests` uses, with
//  fabricated host and values.
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("XcodebuildRoute — armador test's tee'd test line")
struct XcodebuildRouteTestLineTests {
    /// A Tuist upload response line, as `--verbose` prints it — fabricated account, ids and signature.
    private static let presignedLine = """
      - Body: {"data":{"url":"https://storage.example.dev/bucket/account/project/runs/0000/result_bundle.zip\
    ?partNumber=1&uploadId=1111-2222&X-Amz-Algorithm=AWS4-HMAC-SHA256\
    &X-Amz-Credential=tid_EXAMPLEKEY%2F20261014%2Fauto%2Fs3%2Faws4_request&X-Amz-Date=20261014T140730Z\
    &X-Amz-Expires=120&X-Amz-SignedHeaders=host\
    &X-Amz-Signature=354a9bd95bdbcede90ba5868ee6f2678b6e073ef3952d939c22f17f522312c18"},"status":"success"}
    """

    /// What `redact` makes of ``presignedLine``: the same line, the two secret values replaced in place.
    private static let redactedLine = """
      - Body: {"data":{"url":"https://storage.example.dev/bucket/account/project/runs/0000/result_bundle.zip\
    ?partNumber=1&uploadId=1111-2222&X-Amz-Algorithm=AWS4-HMAC-SHA256\
    &X-Amz-Credential=[REDACTED]&X-Amz-Date=20261014T140730Z\
    &X-Amz-Expires=120&X-Amz-SignedHeaders=host\
    &X-Amz-Signature=[REDACTED]"},"status":"success"}
    """

    /// xcodebuild-shaped lines with no presigned URL — a blank line and a CRLF line among them.
    private static let plainLines = [
        "Test Suite 'All tests' started at 2026-10-16 10:00:00.000.",
        "",
        "Test Case 'Suite.query()' passed (0.001 seconds): a=b&c=d is not a signature\r",
        "** TEST SUCCEEDED **"
    ]

    /// A fresh raw-log path in the system temporary directory, removed by the caller.
    private func makeRawLog() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("tee-test-line-\(UUID().uuidString).log")
    }

    /// `printf '%s\n' <lines…>`: prints each line verbatim with a newline — the stand-in producer.
    private func printing(_ lines: [String]) -> (program: String, arguments: [String]) {
        ("printf", ["%s\\n"] + lines)
    }

    @Test("via-tuist: a presigned URL line reaches the console and the raw log redacted")
    func viaTuistRedactsPresignedLine() async throws {
        // Given: a producer printing an xcodebuild line, then Tuist's presigned upload line, and a raw log.
        let rawLog = makeRawLog()
        defer {
            try? FileManager.default.removeItem(at: rawLog)
        }
        let launch = printing(["** TEST SUCCEEDED **", Self.presignedLine])

        // When: the via-tuist route tees it.
        let console = try await XcodebuildRoute.viaTuist.teeTestLine(launch, into: rawLog)

        // Then: the console copy and the saved log carry the redacted line, and no secret value.
        let expected = "** TEST SUCCEEDED **\n" + Self.redactedLine + "\n"
        #expect(console == expected, "the console sink receives the line redacted")
        #expect(!console.contains("354a9bd95bdbcede"), "no signature value reaches the console")
        #expect(!console.contains("tid_EXAMPLEKEY"), "no credential value reaches the console")
        let saved = try String(contentsOf: rawLog, encoding: .utf8)
        #expect(saved == expected, "the raw log is the same redacted stream")
    }

    @Test("a line without a presigned URL passes byte for byte on either route",
          arguments: XcodebuildRoute.allCases)
    func plainLinesPassUnchanged(route: XcodebuildRoute) async throws {
        // Given: a producer printing xcodebuild-shaped lines (a blank one and a CRLF one), and a raw log.
        let rawLog = makeRawLog()
        defer {
            try? FileManager.default.removeItem(at: rawLog)
        }

        // When: the route tees them.
        let console = try await route.teeTestLine(printing(Self.plainLines), into: rawLog)

        // Then: the console copy and the saved log are exactly what the producer printed.
        let expected = Data(Self.plainLines.map { $0 + "\n" }.joined().utf8)
        #expect(Data(console.utf8) == expected, "the console copy is byte-identical")
        #expect(try Data(contentsOf: rawLog) == expected, "the raw log is byte-identical")
    }

    @Test("a failing producer's exit code is thrown as before, its output still tee'd")
    func producerExitCodeIsThrown() async throws {
        // Given: a producer that prints a presigned line and exits 65, as a red xcodebuild run does.
        let rawLog = makeRawLog()
        defer {
            try? FileManager.default.removeItem(at: rawLog)
        }
        let script = "printf '%s\\n' \"$1\"; exit 65"

        // When: the via-tuist route tees it.
        let error = await #expect(throws: CommandError.self) {
            try await XcodebuildRoute.viaTuist.teeTestLine(("sh", ["-c", script, "sh", Self.presignedLine]),
                                                           into: rawLog)
        }

        // Then: the producer's code is the thrown one, and the log holds the redacted line.
        #expect(error?.exitCode == 65)
        #expect(try String(contentsOf: rawLog, encoding: .utf8) == Self.redactedLine + "\n")
    }

    @Test("the direct route has no line filter; via-tuist redacts")
    func lineFilterPerRoute() {
        // Given/When: each route's filter.
        // Then: direct passes the stream on whole; via-tuist runs the redacting filter.
        #expect(XcodebuildRoute.direct.testLineFilter == nil)
        #expect(XcodebuildRoute.viaTuist.testLineFilter is PresignedURLRedactingFilter)
    }
}
