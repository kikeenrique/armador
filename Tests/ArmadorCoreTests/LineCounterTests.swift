//
//  LineCounterTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("LineCounter")
struct LineCounterTests {
    @Test("an empty file has no lines")
    func empty() {
        // Given/When/Then: no newline byte, no line — exactly what `wc -l` reports.
        #expect(LineCounter.lines(in: Data()) == 0)
    }

    @Test("counts one line per trailing newline")
    func trailingNewline() {
        // Given: three complete lines, each terminated.
        let data = Data("a\nb\nc\n".utf8)

        // When/Then: three newline bytes, three lines.
        #expect(LineCounter.lines(in: data) == 3)
    }

    @Test("a final line with no newline is NOT counted, matching wc -l")
    func noTrailingNewline() {
        // Given: three lines of text but only two terminators.
        let data = Data("a\nb\nc".utf8)

        // When/Then: `wc -l` says 2, and so do we — the doc's numbers must be reproducible with it.
        #expect(LineCounter.lines(in: data) == 2)
    }

    @Test("CRLF contributes one line, not two")
    func crlf() {
        // Given: Windows line endings.
        let data = Data("a\r\nb\r\n".utf8)

        // When/Then: only the `\n` bytes count; the `\r` is just content.
        #expect(LineCounter.lines(in: data) == 2)
    }

    @Test("reads a file from disk, and answers nil for one that is not there")
    func fromDisk() throws {
        // Given: a file with two terminated lines in a throwaway directory.
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("lc-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("Sample.swift")
        try Data("import Foundation\nstruct A {}\n".utf8).write(to: file)

        // When/Then: the file counts, and a tracked-but-missing path reports nil rather than 0.
        #expect(LineCounter.lines(atPath: file.path) == 2)
        #expect(LineCounter.lines(atPath: directory.appendingPathComponent("Gone.swift").path) == nil)
    }
}
