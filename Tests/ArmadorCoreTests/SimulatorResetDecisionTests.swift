//
//  SimulatorResetDecisionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

/// The reset `armador sim-reset` runs: each platform's default, the flags that force one, and the refusals.
@Suite("SimulatorResetDecision")
struct SimulatorResetDecisionTests {
    @Test("with no flag, iOS and tvOS get the light reset and visionOS the full one", arguments: [
        (Platform.iOS, SimulatorResetKind.light),
        (Platform.tvOS, SimulatorResetKind.light),
        (Platform.visionOS, SimulatorResetKind.full)
    ])
    func platformDefault(platform: Platform, expected: SimulatorResetKind) throws {
        // Given/When: the platform alone.
        let decision = try SimulatorResetDecision(platform: platform, full: false, light: false)

        // Then: its default kind, chosen by the platform, and the line says so.
        #expect(decision.kind == expected)
        #expect(decision.reason == .platformDefault)
        #expect(SimulatorResetDecision.defaultKind(for: platform) == expected)
        #expect(decision.line.hasSuffix("— the default for \(platform.rawValue)"))
    }

    @Test("--full forces the full reset and --light the light one, on every simulator platform", arguments: [
        (Platform.iOS, true, SimulatorResetKind.full, "--full"),
        (Platform.iOS, false, SimulatorResetKind.light, "--light"),
        (Platform.visionOS, true, SimulatorResetKind.full, "--full"),
        (Platform.visionOS, false, SimulatorResetKind.light, "--light"),
        (Platform.tvOS, true, SimulatorResetKind.full, "--full"),
        (Platform.tvOS, false, SimulatorResetKind.light, "--light")
    ])
    func forced(platform: Platform, full: Bool, expected: SimulatorResetKind, flag: String) throws {
        // Given/When: one of the two flags.
        let decision = try SimulatorResetDecision(platform: platform, full: full, light: !full)

        // Then: the flag's kind, whatever the platform's default, and the line names the flag.
        #expect(decision.kind == expected)
        #expect(decision.reason == .flag(flag))
        #expect(decision.line.hasSuffix("— forced by \(flag)"))
    }

    @Test("both flags are refused")
    func bothFlags() {
        // Given/When/Then: --full and --light together.
        #expect(throws: SimulatorResetDecisionError.bothFlags) {
            try SimulatorResetDecision(platform: .iOS, full: true, light: true)
        }
    }

    @Test("macOS has no simulator to reset, flags or not", arguments: [(false, false), (true, false), (false, true)])
    func macOS(full: Bool, light: Bool) {
        // Given/When/Then: the host platform.
        #expect(throws: SimulatorResetDecisionError.noSimulator(.macOS)) {
            try SimulatorResetDecision(platform: .macOS, full: full, light: light)
        }
    }

    @Test("the line names the reset and why")
    func line() throws {
        // Given: iOS's default and visionOS's default.
        let light = try SimulatorResetDecision(platform: .iOS, full: false, light: false)
        let full = try SimulatorResetDecision(platform: .visionOS, full: false, light: false)

        // When/Then: one line each, the kind first.
        #expect(light.line == "▶ sim-reset: light reset (the scheme's apps, their privacy grants and the keychain, "
            + "in place) — the default for ios")
        #expect(full.line == "▶ sim-reset: full reset (shutdown, factory erase, boot) — the default for visionos")
        #expect(!light.resetsCompanion)
        #expect(!full.resetsCompanion)
    }

    @Test("watchOS defaults to the light reset and resets its paired phone too, whatever the flag")
    func watch() throws {
        // Given/When: the watch's default, and the watch forced to the full reset.
        let standard = try SimulatorResetDecision(platform: .watchOS, full: false, light: false)
        let forced = try SimulatorResetDecision(platform: .watchOS, full: true, light: false)

        // Then: light by default; the paired phone is reset in both, and the line says so.
        #expect(standard.kind == .light)
        #expect(standard.reason == .platformDefault)
        #expect(standard.resetsCompanion)
        #expect(forced.kind == .full)
        #expect(forced.resetsCompanion)
        #expect(standard.line.hasSuffix("— the default for watchos; the paired phone gets the light reset"))
    }
}
