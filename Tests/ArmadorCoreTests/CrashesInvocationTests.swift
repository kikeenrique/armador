//
//  CrashesInvocationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("CrashesInvocation")
struct CrashesInvocationTests {
    private let identifiers = ["com.example.app", "com.example.app.widget"]

    @Test("macOS reads the Mac's own processes, one --bundle per identifier, nothing else by default")
    func macDefaults() throws {
        // Given: the macOS target and an app with one extension.
        let target = try #require(CrashesInvocation.target(platform: .macOS, simulatorUDID: nil))

        // When: the arguments are built with no option typed.
        let arguments = CrashesInvocation(target: target, bundleIdentifiers: identifiers).arguments

        // Then: manzanero's own defaults apply, so no --since or --limit is passed.
        #expect(arguments == ["crashes", "--mac", "--bundle", "com.example.app", "--bundle", "com.example.app.widget"])
    }

    @Test("a simulator platform names the checkout's device by UDID", arguments: [Platform.iOS, .visionOS])
    func simulator(platform: Platform) throws {
        // Given: the checkout's device for the platform.
        let target = try #require(CrashesInvocation.target(platform: platform, simulatorUDID: "<udid>"))

        // When: the arguments are built.
        let arguments = CrashesInvocation(target: target, bundleIdentifiers: ["com.example.app"]).arguments

        // Then: --simulator carries the UDID, never --mac.
        #expect(arguments == ["crashes", "--simulator", "<udid>", "--bundle", "com.example.app"])
    }

    @Test("a simulator platform without a device has no target")
    func simulatorWithoutDevice() {
        // Given/When/Then: iOS with no UDID resolves nothing, so the command cannot run a Mac read instead.
        #expect(CrashesInvocation.target(platform: .iOS, simulatorUDID: nil) == nil)
    }

    @Test("the options pass through verbatim, in manzanero's synopsis order")
    func passThrough() {
        // Given: every option typed, values manzanero validates (an ISO date, a limit, a dSYM path).
        let invocation = CrashesInvocation(target: .simulator(udid: "<udid>"),
                                           bundleIdentifiers: ["com.example.app"],
                                           since: "2026-01-01T10:00:00Z",
                                           limit: "12",
                                           symbols: "build/App.app.dSYM",
                                           failOnCrash: true)

        // When/Then: each reaches manzanero as typed, the verdict flag last.
        #expect(invocation.arguments == [
            "crashes", "--simulator", "<udid>", "--bundle", "com.example.app",
            "--since", "2026-01-01T10:00:00Z", "--limit", "12", "--symbols", "build/App.app.dSYM",
            "--fail-on-crash"
        ])
    }

    @Test("the version is read from `manzanero --version`", arguments: [
        ("manzanero 0.5.0\n", "0.5.0"),
        ("manzanero 0.4.0", "0.4.0"),
        ("0.6.1-beta.2\n", "0.6.1-beta.2"),
        ("manzanero\n", nil)
    ])
    func version(output: String, expected: String?) {
        // Given/When/Then: the last word starting with a digit, nil when there is none.
        #expect(CrashesInvocation.manzaneroVersion(fromOutput: output) == expected)
    }

    @Test("manzanero 0.5.0 and later run; an older one stops with one line naming both versions")
    func floor() {
        // Given/When/Then: the first version with `crashes` and a later one pass.
        #expect(CrashesInvocation.manzaneroStopLine(found: "0.5.0") == nil)
        #expect(CrashesInvocation.manzaneroStopLine(found: "1.0") == nil)
        // Then: an older one is named beside the floor.
        #expect(CrashesInvocation.manzaneroStopLine(found: "0.4.0")
            == "✗ crashes runs `manzanero crashes`, which needs manzanero 0.5.0 or later; manzanero 0.4.0 is "
            + "installed. Pin it in the app's mise.toml [tools] and run mise install.")
    }

    @Test("a missing manzanero stops with one line saying it is not installed")
    func missing() {
        // Given/When: no version could be read. Then: the line says so and names the floor.
        #expect(CrashesInvocation.manzaneroStopLine(found: nil)
            == "✗ crashes runs `manzanero crashes`, which needs manzanero 0.5.0 or later; manzanero is not "
            + "installed. Pin it in the app's mise.toml [tools] and run mise install.")
    }
}
