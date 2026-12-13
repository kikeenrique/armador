//
//  CrashReporterDialogSettingTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The crash-dialog line of `armador machine`: a pass for every mode but `developer`, a warning with the
/// remedy for `developer`, and the JSON shape.
@Suite("CrashReporterDialogSetting")
struct CrashReporterDialogSettingTests {
    @Test("an unset key or a quiet mode passes, naming it", arguments: [
        (nil as String?, "✓ crash dialogs: unset (no dialog for background processes)"),
        ("", "✓ crash dialogs: unset (no dialog for background processes)"),
        ("crashreport\n", "✓ crash dialogs: crashreport (no dialog for background processes)"),
        ("basic", "✓ crash dialogs: basic (no dialog for background processes)"),
        ("server", "✓ crash dialogs: server (no dialog for background processes)"),
        ("none", "✓ crash dialogs: none (no dialog for background processes)")
    ])
    func quietModes(output: String?, line: String) {
        // Given/When: what `defaults read` printed, nil when it failed.
        let setting = CrashReporterDialogSetting(defaultsOutput: output)

        // Then: no warning, and the mode named.
        #expect(!setting.showsBackgroundCrashes)
        #expect(setting.line == line)
    }

    @Test("developer mode warns and names the remedy")
    func developerMode() {
        // Given/When: the developer mode.
        let setting = CrashReporterDialogSetting(defaultsOutput: "developer\n")

        // Then: a warning line, not a pass, that carries the command restoring the default.
        #expect(setting.showsBackgroundCrashes)
        #expect(setting.line.hasPrefix("⚠︎ crash dialogs: developer"))
        #expect(setting.line.contains("`defaults delete com.apple.CrashReporter DialogType`"))
    }

    @Test("the JSON says unset rather than leaving the key out, and reads back")
    func json() throws {
        // Given: an unset key.
        let setting = CrashReporterDialogSetting(defaultsOutput: nil)

        // When: it is encoded and decoded.
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(setting)

        // Then: both keys present, and the value survives the round trip.
        #expect(String(decoding: data, as: UTF8.self) == #"{"dialogType":"unset","showsBackgroundCrashes":false}"#)
        #expect(try JSONDecoder().decode(CrashReporterDialogSetting.self, from: data) == setting)
    }
}
