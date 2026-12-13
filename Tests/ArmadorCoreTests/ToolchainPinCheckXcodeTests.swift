//
//  ToolchainPinCheckXcodeTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `archive`, `export` and `release-all` run the Xcode half of `armador machine`'s pin check first
//  (`ToolchainPinCheck.xcodeFailure`): a pinned Xcode that answers goes on, another one stops the
//  command with `machine`'s message, and no pin checks nothing.
//

import ArmadorCore
import Testing

@Suite("ToolchainPinCheck — the Xcode check a release command runs")
struct ToolchainPinCheckXcodeTests {
    private static let developerDirectory = "/Applications/Xcode-26.6.app/Contents/Developer"

    @Test("pinned and matching goes on")
    func matching() {
        // Given: a pin and an xcodebuild that reports the same version.
        let output = "Xcode 26.6\nBuild version 17A100\n"

        // When: the decision is taken.
        let failure = ToolchainPinCheck.xcodeFailure(pinnedXcodeVersion: "26.6",
                                                     versionOutput: output,
                                                     developerDirectory: Self.developerDirectory)

        // Then: nothing stops the command.
        #expect(failure == nil)
    }

    @Test("pinned and different stops with machine's message")
    func different() throws {
        // Given: a pin and an xcodebuild that reports another version.
        let output = "Xcode 26.5\nBuild version 17A50\n"

        // When: the decision is taken.
        let failure = try #require(ToolchainPinCheck.xcodeFailure(pinnedXcodeVersion: "26.6",
                                                                  versionOutput: output,
                                                                  developerDirectory: Self.developerDirectory))

        // Then: it is the very failure `machine` reports for the same drift, both values named.
        let machine = ToolchainPinCheck.failures(pins: .init(xcodeVersion: "26.6", runtimeVersion: "26.6"),
                                                 reportedXcodeVersion: "26.5",
                                                 developerDirectory: Self.developerDirectory,
                                                 missingRuntimeHeadings: [],
                                                 serviceSelectedXcodeVersion: nil)
        #expect(machine == [failure])
        #expect(failure.message.contains("XCODE_VERSION pins 26.6"))
        #expect(failure.message.contains("reports 26.5"))
    }

    @Test("no pin goes on, whatever answers", arguments: [nil, "", "  "])
    func noPin(pin: String?) {
        // Given: no XCODE_VERSION, an empty one or a blank one.
        // When: the decision is taken against any output.
        let failure = ToolchainPinCheck.xcodeFailure(pinnedXcodeVersion: pin,
                                                     versionOutput: "Xcode 26.5\n",
                                                     developerDirectory: Self.developerDirectory)

        // Then: nothing stops the command.
        #expect(failure == nil)
    }
}
