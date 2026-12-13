//
//  SystemInfoTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("SystemInfo")
struct SystemInfoTests {
    private static var hostIsDarwin: Bool {
        #if canImport(Darwin)
            true
        #else
            false
        #endif
    }

    /// A `sysctlbyname` reply: the bytes, a NUL terminator, and `count` bytes of slack — the shape the
    /// kernel actually hands back, since `size` is a buffer length and not the string length.
    private static func reply(_ text: String, slack: Int = 0) -> [CChar] {
        Array(text.utf8).map { CChar(bitPattern: $0) } + [CChar](repeating: 0, count: 1 + slack)
    }

    @Test("a NUL-terminated reply decodes to just the text before the terminator")
    func decodesUpToTheTerminator() {
        // Given: a hardware model the way sysctl returns it — terminator plus trailing slack.
        let buffer = Self.reply("Mac16,10", slack: 3)

        // When: the buffer is decoded.
        let value = SystemInfo.decodeSysctlString(buffer)

        // Then: neither the terminator nor the slack survives as characters.
        #expect(value == "Mac16,10", "the decode truncates at the first NUL, it does not decode past it")
    }

    @Test("surrounding whitespace and newlines are trimmed")
    func trimsWhitespace() {
        // Given: a CPU brand string padded the way some sysctl keys pad theirs.
        let buffer = Self.reply("  Apple M4 Pro \n")

        // When: the buffer is decoded.
        let value = SystemInfo.decodeSysctlString(buffer)

        // Then: only the brand is left.
        #expect(value == "Apple M4 Pro")
    }

    @Test("a reply that is empty, or only whitespace, reads as no value")
    func emptyReplyIsNil() {
        // Given/When/Then: an immediate terminator, and a whitespace-only reply, are both "no value" —
        // the callers (`hardwareModel`, `cpuBrand`) fall back to "unknown" rather than report a blank.
        #expect(SystemInfo.decodeSysctlString(Self.reply("")) == nil)
        #expect(SystemInfo.decodeSysctlString(Self.reply("   ")) == nil)
        #expect(SystemInfo.decodeSysctlString([]) == nil, "a zero-length reply is no value too")
    }

    @Test("a multi-byte UTF-8 reply survives the decode intact")
    func decodesMultiByteUTF8() {
        // Given: a reply whose bytes are not all ASCII — a negative `CChar` is a UTF-8 continuation
        // byte, never a code unit of its own.
        let buffer = Self.reply("Máquina ▸ M4")

        // When: the buffer is decoded.
        let value = SystemInfo.decodeSysctlString(buffer)

        // Then: the text round-trips rather than turning into replacement characters.
        #expect(value == "Máquina ▸ M4")
    }

    @Test("a reply that is not valid UTF-8 reads as no value, never as replacement characters")
    func invalidUTF8IsNil() {
        // Given: a lone 0xFF, which no UTF-8 sequence may contain.
        let buffer: [CChar] = [CChar(bitPattern: 0xFF), 0]

        // When/Then: the failable decode rejects it, so the caller falls back to "unknown" rather than
        // reporting a machine model made of U+FFFD.
        #expect(SystemInfo.decodeSysctlString(buffer) == nil)
    }

    /// Platform scope: the two reads are `sysctlbyname`, which only Darwin has; elsewhere they answer nil
    /// by design, so there is nothing live to check.
    @Test("the live reads answer with a plausible machine", .enabled(if: SystemInfoTests.hostIsDarwin))
    func liveReadsArePlausible() {
        // Given/When: the two string reads that go through the decode on this host.
        let model = SystemInfo.hardwareModel
        let chip = SystemInfo.cpuBrand

        // Then: both answered, and neither carries a stray NUL from the buffer.
        #expect(model?.isEmpty == false)
        #expect(chip?.isEmpty == false)
        #expect(model?.contains("\0") == false, "the terminator must never reach the reported value")
        #expect(chip?.contains("\0") == false)
    }
}
