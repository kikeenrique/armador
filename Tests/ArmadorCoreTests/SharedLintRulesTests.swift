//
//  SharedLintRulesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ArmadorSupport
import Foundation
import Testing

/// What the shared lint rules' patterns match, read from the file armador ships. SwiftLint applies
/// them with ICU regular expressions, as `NSRegularExpression` does; `match_kinds` filters are
/// SwiftLint's and are not exercised here.
@Suite("Shared lint rules — what each pattern matches")
struct SharedLintRulesTests {
    /// The single-quoted `regex:` value of the custom rule `id` in the shipped lint file.
    static func pattern(_ id: String) throws -> NSRegularExpression {
        let url = SupportBundle.moduleResourceDirectory.appendingPathComponent(SupportFiles.swiftlintFileName)
        let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
        let start = try #require(lines.firstIndex(of: "  \(id):"))
        let line = try #require(lines[start...].first { $0.hasPrefix("    regex: '") })
        let value = line.dropFirst("    regex: '".count).dropLast()
        return try NSRegularExpression(pattern: String(value))
    }

    static func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    @Test("a negated platform condition on an #if or #elseif line matches; a positive one does not")
    func positivePlatformConditions() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("positive_platform_conditions")

        // When/Then: every negation of os() matches, positive conditions and other negations do not. The
        // inputs are string literals the rule itself would report, so it is off for these three lines.
        // swiftlint:disable positive_platform_conditions
        #expect(Self.matches(regex, "#if !os(tvOS)"))
        #expect(Self.matches(regex, "#elseif !os(watchOS)"))
        #expect(Self.matches(regex, "#if os(iOS) && !os(visionOS)"))
        // swiftlint:enable positive_platform_conditions
        #expect(!Self.matches(regex, "#if os(visionOS)"))
        #expect(!Self.matches(regex, "#if os(iOS) || os(macOS)"))
        #expect(!Self.matches(regex, "#if !DEBUG"))
        #expect(!Self.matches(regex, "let shown = !os.isEmpty"))
    }

    @Test("a logger message without the file/function prefix matches, wrapped or not; a prefixed one does not")
    func loggerMessagePrefix() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("logger_message_prefix")

        // When/Then: bare messages match, on one line or wrapped over three; the prefix and its forwarded
        // form pass, and so does a call on a logger of another name. The first input is a string literal
        // the rule itself would report.
        // swiftlint:disable:next logger_message_prefix
        #expect(Self.matches(regex, #"logger.info("started")"#))
        #expect(Self.matches(regex, "logger\n    .error(\n        \"failed\""))
        #expect(!Self.matches(regex, #"logger.info("\(#fileID)/\(#function) started")"#))
        #expect(!Self.matches(regex, #"logger.debug("\(fileID)/\(function) forwarded")"#))
        #expect(!Self.matches(regex, #"ArmadorLog.output.info("printed")"#))
    }

    @Test(
        "a logger whose name ends in Logger, or reached through self or Self, is judged: no prefix matches, the prefix passes"
    )
    func loggerMessagePrefixNamedLoggers() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("logger_message_prefix")

        // When/Then: an unprefixed message on a capitalised logger name, on a static logger and on a stored
        // one matches. They are string literals the rule itself would report.
        // swiftlint:disable logger_message_prefix
        #expect(Self.matches(regex, #"probeLogger.info("started")"#))
        #expect(Self.matches(regex, #"Self.logger.debug("started")"#))
        #expect(Self.matches(regex, #"self.networkLogger.error("failed")"#))
        // swiftlint:enable logger_message_prefix

        // When/Then: the same calls with the prefix pass.
        #expect(!Self.matches(regex, #"probeLogger.info("\(#fileID)/\(#function) started")"#))
        #expect(!Self.matches(regex, #"Self.logger.debug("\(#fileID)/\(#function) started")"#))
        #expect(!Self.matches(regex, #"self.networkLogger.error("\(#fileID)/\(#function) failed")"#))
    }

    @Test("a prefix with privacy: .public on either half passes; .private on a half or no prefix matches")
    func loggerMessagePrefixPublicPrivacy() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("logger_message_prefix")

        // When/Then: the public form passes on both halves, on the first only and on the second only, with
        // or without a space after the comma.
        #expect(!Self.matches(regex, #"logger.info("\(#fileID, privacy: .public)/\(#function, privacy: .public) a")"#))
        #expect(!Self.matches(regex, #"logger.info("\(#fileID,privacy: .public)/\(#function,privacy: .public) a")"#))
        #expect(!Self.matches(regex, #"logger.info("\(#fileID, privacy: .public)/\(#function) a")"#))
        #expect(!Self.matches(regex, #"logger.info("\(#fileID,privacy: .public)/\(#function) a")"#))
        #expect(!Self.matches(regex, #"logger.info("\(#fileID)/\(#function, privacy: .public) a")"#))
        #expect(!Self.matches(regex, #"logger.info("\(#fileID)/\(#function,privacy: .public) a")"#))

        // When/Then: a private half and a message with no prefix still match. They are string literals the
        // rule itself would report.
        // swiftlint:disable logger_message_prefix
        #expect(Self.matches(regex, #"logger.info("\(#fileID, privacy: .private)/\(#function) a")"#))
        #expect(Self.matches(regex, #"logger.info("\(#fileID)/\(#function, privacy: .private) a")"#))
        #expect(Self.matches(regex, #"logger.error("failed")"#))
        // swiftlint:enable logger_message_prefix
    }

    @Test("an absolute home path matches; a placeholder does not")
    func noMachineLocalPaths() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("no_machine_local_paths")

        // When/Then: a real-looking home path matches, the documented placeholder does not. The path is
        // split so this file does not carry one itself.
        #expect(Self.matches(regex, "/Users" + "/someone/Developer"))
        #expect(!Self.matches(regex, "/Users/<name>/"))
    }

    @Test("an informal id or a date matches; formal ids and standards do not")
    func noWorkIdsInComments() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("no_work_ids_in_comments")

        // When/Then: board labels and an ISO date match; the formal kinds, standards and Display P3 do not.
        #expect(Self.matches(regex, "// fixes B4"))
        #expect(Self.matches(regex, "// see TC-129"))
        #expect(Self.matches(regex, "// changed 2026-01-02"))
        #expect(!Self.matches(regex, "// see TASK-0013 and ADR-0003"))
        #expect(!Self.matches(regex, "// SE-0461, UTF-8, SHA-256"))
        #expect(!Self.matches(regex, "// the Display P3 colour space"))
    }

    @Test("a cipher, hash, checksum or time-zone name with its number is a standard name, not an informal id")
    func noWorkIdsInCommentsStandardNames() throws {
        // Given: the shipped pattern.
        let regex = try Self.pattern("no_work_ids_in_comments")

        // When/Then: a cipher with its key size, a hash, a checksum and a time-zone offset do not match.
        #expect(!Self.matches(regex, "// AES-256 in GCM mode, RSA-2048 and ECDSA-384 keys"))
        #expect(!Self.matches(regex, "// an MD-5 digest and a CRC-32 checksum"))
        #expect(!Self.matches(regex, "// the server sends GMT-03 and UTC-5 offsets"))

        // When/Then: a board label of the same shape still matches.
        #expect(Self.matches(regex, "// see QA-12"))
    }
}
