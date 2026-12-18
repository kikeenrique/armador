//
//  BuildSettingArgumentsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("BuildSettingArguments")
struct BuildSettingArgumentsTests {
    /// One setting of each name `BuildSettingArguments.buildLocationSettings` holds.
    private static let buildLocations = [
        "SYMROOT=/elsewhere",
        "OBJROOT=/elsewhere",
        "BUILD_DIR=x",
        "BUILD_ROOT=x",
        "CONFIGURATION_BUILD_DIR=x"
    ]

    @Test("build settings typed after -- pass: KEY=VALUE, an empty value, a value with = and spaces")
    func settingsPass() {
        // Given: settings as a task would type them after `--`.
        let arguments = ["EXAMPLE_FLAG=YES", "_PRIVATE=", "OTHER_SWIFT_FLAGS=-D EXAMPLE=1", "A1=b"]

        // When/Then: none is refused.
        #expect(BuildSettingArguments.refusal(arguments: arguments) == nil)
        #expect(BuildSettingArguments.refusal(arguments: []) == nil)
    }

    @Test("a flag or a bare word after -- is refused, naming it, so no -derivedDataPath comes in",
          arguments: ["-derivedDataPath", "-configuration", "--verbose", "Release", "=YES", "1KEY=x", "KEY-NAME=x"])
    func nonSettingRefused(argument: String) throws {
        // Given: a valid setting before the argument that is not one.
        let arguments = ["EXAMPLE_FLAG=YES", argument, "elsewhere"]

        // When: the arguments are checked.
        let refusal = try #require(BuildSettingArguments.refusal(arguments: arguments))

        // Then: one line naming the first offending argument.
        #expect(refusal.contains("`\(argument)`"))
        #expect(refusal.contains("KEY=VALUE"))
        #expect(!refusal.contains("\n"))
    }

    @Test("a setting that moves the build folder is refused: the build stays where Xcode builds",
          arguments: buildLocations)
    func buildLocationRefused(argument: String) throws {
        // Given/When: the setting alone after `--`.
        let refusal = try #require(BuildSettingArguments.refusal(arguments: [argument]))

        // Then: refused, naming it.
        #expect(refusal.contains("`\(argument)`"))
        #expect(refusal.contains("build folder"))
    }
}
