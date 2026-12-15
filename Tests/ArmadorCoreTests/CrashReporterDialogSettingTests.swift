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

    @Test("a read that fails on the unset key is the unset mode, in either wording defaults uses", arguments: [
        "Error: Could not find key 'DialogType' in domain 'com.apple.CrashReporter'.\n",
        "The domain/default pair of (com.apple.CrashReporter, DialogType) does not exist\n"
    ])
    func unsetKeyRead(output: String) throws {
        // Given/When: `defaults read` exited 1 with its message for the unset key on the captured stream.
        let setting = try #require(CrashReporterDialogSetting(defaultsExitCode: 1, output: output))

        // Then: the unset pass line, with nothing of the message in it.
        #expect(setting.line == "✓ crash dialogs: unset (no dialog for background processes)")
    }

    @Test("a read that succeeds names the mode")
    func successfulRead() {
        // Given/When: `defaults read` exited 0 with the developer mode.
        let setting = CrashReporterDialogSetting(defaultsExitCode: 0, output: "developer\n")

        // Then: the developer mode.
        #expect(setting?.showsBackgroundCrashes == true)
    }

    @Test("a read that fails for another reason is no setting, and its warning carries the exit and the message")
    func failedRead() {
        // Given: `defaults` that could not be launched.
        let output = "defaults: Executable not found\n"

        // When: the read is judged and its warning made.
        let setting = CrashReporterDialogSetting(defaultsExitCode: 127, output: output)
        let line = CrashReporterDialogSetting.readFailureLine(exitCode: 127, output: output)

        // Then: no setting, and a warning saying what failed.
        #expect(setting == nil)
        #expect(line == "⚠︎ crash dialogs: `defaults read com.apple.CrashReporter DialogType` failed (exit 127): "
            + "defaults: Executable not found")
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
        #expect(String(data: data, encoding: .utf8) == #"{"dialogType":"unset","showsBackgroundCrashes":false}"#)
        #expect(try JSONDecoder().decode(CrashReporterDialogSetting.self, from: data) == setting)
    }
}
