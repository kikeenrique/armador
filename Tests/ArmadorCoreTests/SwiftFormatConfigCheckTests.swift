//
//  SwiftFormatConfigCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("swiftlint-config-check — the app's own .swift-format only adds to the shared one")
struct SwiftFormatConfigCheckTests {
    static let shared = """
    # shared
    --swift-version 6.0
    --maxwidth 130
    --commas inline
    --disable nestedIf
    --enable wrapSwitchCases
    """

    static func report(_ contents: String) -> SharedSettingsReport {
        let options = SwiftFormatConfigCheck.formattingOptions(in: """

        --max-width        Maximum length of a line before wrapping
        --trailing-commas  Include trailing commas
        --wrap-return-type
                           Function return type wrapping
        """)
        return SwiftFormatConfigCheck.differences(
            contents: contents,
            configName: ".swift-format",
            shared: shared,
            formattingOptions: options,
            paths: SourcePathCheck(sourceFolders: ["Modules/Alpha/Sources"], swiftFiles: ["Modules/Alpha/Sources/A.swift"])
        )
    }

    @Test("an option the shared file does not set, a further rule and an exclusion of other code are listed")
    func allowed() {
        // Given/When: one of each, with comments.
        let report = Self.report("""
        # own
        --wrapreturntype if-multiline # long signatures
        --enable isEmpty, todos
        --exclude Vendor
        """)

        // Then: one line each, and nothing refused.
        #expect(report == SharedSettingsReport(allowed: [
            "own formatter option: --wrapreturntype if-multiline",
            "own formatter rule: isEmpty",
            "own formatter rule: todos",
            ".swift-format reads: every folder; leaves out: Vendor"
        ]))
    }

    @Test("an option the shared file sets is refused with any value and in any spelling",
          arguments: ["--maxwidth 100", "--max-width 130", "--MaxWidth 100", "-maxwidth 100"])
    func sharedOption(line: String) {
        // Given/When/Then: the line names the file, the option and the shared value.
        #expect(Self.report(line) == SharedSettingsReport(refused: [
            ".swift-format: \(line), the shared value is '130' — remove it"
        ]))
    }

    @Test("the current name of an option the shared file sets under its older one is refused")
    func olderName() {
        #expect(Self.report("--trailing-commas always").refused == [
            ".swift-format: --trailing-commas always, the shared value is 'inline' — remove it"
        ])
    }

    @Test("a rule switched off, a shared rule named again, own code left out and any other option are refused",
          arguments: [
              "--disable isEmpty",
              "--enable nestedIf",
              "--enable wrapSwitchCases",
              "--exclude Modules",
              "--rules indent",
              "--filter Modules",
              "[section]"
          ])
    func refused(line: String) {
        // Given/When/Then: one refused line, naming the file.
        let report = Self.report(line)
        #expect(report.refused.count == 1)
        #expect(report.refused.first?.hasPrefix(".swift-format: ") == true)
    }
}
