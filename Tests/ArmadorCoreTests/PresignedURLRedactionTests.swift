//
//  PresignedURLRedactionTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `PresignedURLRedaction`: the raw log of a `--xcodebuild via-tuist` run keeps every line, but the credential-
//  bearing query parameters of a presigned storage URL lose their values. The fixture line has the shape
//  Tuist 4.212.0's `--verbose` HTTP debug output prints for an upload URL, with made-up values.
//

import ArmadorCore
import Testing

@Suite("PresignedURLRedaction")
struct PresignedURLRedactionTests {
    /// A Tuist upload response line, as `--verbose` prints it — fabricated account, ids and signature.
    private static let presignedLine = """
      - Body: {"data":{"url":"https://storage.example.dev/bucket/account/project/runs/0000/result_bundle.zip\
    ?partNumber=1&uploadId=1111-2222&X-Amz-Algorithm=AWS4-HMAC-SHA256\
    &X-Amz-Credential=tid_EXAMPLEKEY%2F20261014%2Fauto%2Fs3%2Faws4_request&X-Amz-Date=20261014T140730Z\
    &X-Amz-Expires=120&X-Amz-SignedHeaders=host\
    &X-Amz-Signature=354a9bd95bdbcede90ba5868ee6f2678b6e073ef3952d939c22f17f522312c18"},"status":"success"}
    """

    @Test("a presigned URL keeps its line, host, path and other parameters; credential and signature are redacted")
    func redactsPresignedURL() {
        // Given: a real-shaped Tuist upload line carrying a presigned URL.
        let line = Self.presignedLine

        // When: it is redacted.
        let redacted = PresignedURLRedaction.redact(line)

        // Then: the secret values are gone, replaced in place, and everything else is still there.
        #expect(!redacted.contains("354a9bd95bdbcede"), "the signature value is removed")
        #expect(!redacted.contains("tid_EXAMPLEKEY"), "the credential value is removed")
        #expect(redacted.contains("&X-Amz-Credential=[REDACTED]&X-Amz-Date=20261014T140730Z"))
        #expect(redacted.contains("&X-Amz-Signature=[REDACTED]\"},\"status\":\"success\"}"))
        #expect(redacted.contains("https://storage.example.dev/bucket/account/project/runs/0000/result_bundle.zip"))
        #expect(redacted.contains("X-Amz-Expires=120"))
        #expect(redacted.hasPrefix("  - Body: {\"data\""), "the line itself is kept")
    }

    @Test("a security token is redacted too, and the match ignores case")
    func redactsSecurityTokenAnyCase() {
        // Given: a URL with a session token and lower-cased parameter names.
        let line = "PUT https://s3.example.com/k?x-amz-security-token=FQoGZXIvYXdzEXAMPLE&x-amz-signature=abc123 200"

        // When: it is redacted.
        let redacted = PresignedURLRedaction.redact(line)

        // Then: both values are replaced, and the text after the URL survives.
        #expect(redacted == "PUT https://s3.example.com/k?x-amz-security-token=[REDACTED]&x-amz-signature=[REDACTED] 200")
    }

    @Test("plain xcodebuild lines pass through byte-for-byte",
          arguments: [
              "Test Suite 'All tests' passed at 2026-10-14 16:07:29.123.",
              "✔ Test \"the test default is direct\" passed after 0.001 seconds.",
              "SwiftCompile normal arm64 Compiling\\ Foo.swift /repo/Sources/Foo.swift (in target 'Foo')",
              "** TEST SUCCEEDED **",
              ""
          ])
    func xcodebuildLinesUnchanged(line: String) {
        // Given: an ordinary xcodebuild output line with no presigned URL.
        // When: it is redacted.
        let redacted = PresignedURLRedaction.redact(line)

        // Then: nothing changed.
        #expect(redacted == line)
    }

    @Test("redacting twice changes nothing more, and a multi-line log keeps its line count")
    func idempotentAndLinePreserving() {
        // Given: a log of an xcodebuild line, the presigned line and another xcodebuild line.
        let log = "** TEST SUCCEEDED **\n\(Self.presignedLine)\nUploaded resultBundle in 0.82s (1 parts)\n"

        // When: it is redacted once, then again.
        let once = PresignedURLRedaction.redact(log)
        let twice = PresignedURLRedaction.redact(once)

        // Then: the second pass is a no-op, and the lines around the URL are untouched.
        #expect(twice == once)
        #expect(once.split(separator: "\n", omittingEmptySubsequences: false).count
            == log.split(separator: "\n", omittingEmptySubsequences: false).count)
        #expect(once.hasPrefix("** TEST SUCCEEDED **\n"))
        #expect(once.hasSuffix("\nUploaded resultBundle in 0.82s (1 parts)\n"))
    }
}
