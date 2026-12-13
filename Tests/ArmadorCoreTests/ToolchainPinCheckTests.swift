//
//  ToolchainPinCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("ToolchainPinCheck")
struct ToolchainPinCheckTests {
    private static let developerDirectory = "/Applications/Xcode-26.6.app/Contents/Developer"
    /// The branch's pins as mise.toml [env] sets them: Xcode 26.6, sim runtime 26.5.
    private static let pins = ToolchainPinCheck.Pins(xcodeVersion: "26.6", runtimeVersion: "26.5")

    /// What `xcodebuild -version` prints: the version line, then the build line nobody pins.
    private static func versionOutput(_ version: String) -> String {
        """
        Xcode \(version)
        Build version 17F62
        """
    }

    @Test("the Xcode version is read off the first line of `xcodebuild -version`")
    func versionIsParsed() {
        // Given/When: the two-line output, and a shape with no version line at all.
        // Then: only the `Xcode <v>` line is read, and a missing one reports nothing rather than
        // guessing from the build number.
        #expect(ToolchainPinCheck.xcodeVersion(fromVersionOutput: Self.versionOutput("26.6")) == "26.6")
        #expect(ToolchainPinCheck.xcodeVersion(fromVersionOutput: "Build version 17F62") == nil)
        #expect(ToolchainPinCheck.xcodeVersion(fromVersionOutput: "") == nil)
    }

    @Test("a pin the toolchain, the runtime and the service all agree with reports no failure")
    func agreementIsSilent() {
        // Given: XCODE_VERSION 26.6, an Xcode reporting 26.6, both runtimes installed, Codemagic
        // having selected 26.6 through its own key.
        // When: the pins are checked.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: "26.6",
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: [],
                                                  serviceSelectedXcodeVersion: "26.6")

        // Then: nothing to say, and the report is the one ✓ line a green preamble prints.
        #expect(failures.isEmpty)
        let report = ToolchainPinCheck.report(failures,
                                              pins: Self.pins,
                                              developerDirectory: Self.developerDirectory)
        #expect(report == "✓ toolchain pin: Xcode 26.6 — \(Self.developerDirectory)")
    }

    @Test("an Xcode that answers with another version fails, naming BOTH versions and the directory")
    func xcodeVersionDriftFails() {
        // Given: the pin says 26.6 but the toolchain at DEVELOPER_DIR reports 27.0 — a stale
        // exported value, or a bundle whose Info.plist and xcodebuild disagree.
        // When: the pins are checked.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: "27.0",
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: [],
                                                  serviceSelectedXcodeVersion: nil)

        // Then: one failure, and a reader can act on it without looking anything up.
        #expect(failures.map(\.subject) == ["Xcode version"])
        #expect(failures[0].message.contains("26.6"))
        #expect(failures[0].message.contains("27.0"))
        #expect(failures[0].message.contains(Self.developerDirectory))
    }

    @Test("an xcodebuild that printed no version line fails rather than passing vacuously")
    func missingVersionLineFails() {
        // Given: output with no `Xcode <v>` line — the tool did not answer the question.
        // When: the pins are checked.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: nil,
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: [],
                                                  serviceSelectedXcodeVersion: nil)

        // Then: a failure, phrased as what was NOT found — an unanswered check is not a passed one.
        #expect(failures.map(\.subject) == ["Xcode version"])
        #expect(failures[0].message.contains("no `Xcode <version>` line"))
    }

    @Test("a SIM_OS_VERSION runtime missing for that Xcode fails, naming the platforms")
    func missingRuntimeFails() {
        // Given: the right Xcode, but its visionOS runtime for the pinned version is not installed —
        // which would otherwise surface mid-lane, after a build had already been paid for.
        // When: the pins are checked.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: "26.6",
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: ["visionOS"],
                                                  serviceSelectedXcodeVersion: nil)

        // Then: one failure naming the pin, the Xcode and the platform that is missing it.
        #expect(failures.map(\.subject) == ["simulator runtime"])
        #expect(failures[0].message.contains("26.5"))
        #expect(failures[0].message.contains("visionOS"))
    }

    @Test("a CI service selector that drifted from the pin fails — the duplicate is checked, not trusted")
    func serviceSelectorDriftFails() {
        // Given: mise.toml pins 26.6 while codemagic.yaml's `xcode:` selects 26.5. That key cannot be
        // derived from mise, so it is a necessary duplicate — and an unchecked duplicate diverges.
        // When: the pins are checked.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: "26.6",
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: [],
                                                  serviceSelectedXcodeVersion: "26.5")

        // Then: the lane reds at its first step, with both files named.
        #expect(failures.map(\.subject) == ["CI service selector"])
        #expect(failures[0].message.contains("codemagic.yaml"))
        #expect(failures[0].message.contains("26.5"))
    }

    @Test("every drift is reported at once, in a fixed order, as ✗ lines")
    func allDriftsAreReportedTogether() {
        // Given: a host where all three checks fail — the state a half-finished bump leaves behind.
        // When: the pins are checked.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: "27.0",
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: ["iOS", "visionOS"],
                                                  serviceSelectedXcodeVersion: "26.5")

        // Then: all three, in order, so one run of the preamble lists everything still to fix rather
        // than one red lane at a time.
        #expect(failures.map(\.subject) == ["Xcode version", "simulator runtime", "CI service selector"])
        let report = ToolchainPinCheck.report(failures,
                                              pins: Self.pins,
                                              developerDirectory: Self.developerDirectory)
        #expect(report.split(separator: "\n").count == 3)
        #expect(report.split(separator: "\n").allSatisfy { $0.hasPrefix("✗ ") })
    }

    @Test("a service that has no version key of its own is not checked against the pin")
    func noServiceSelectorIsNotAFailure() {
        // Given: GitHub, which has no `xcode:` key — its jobs derive everything from mise.
        // When: the pins are checked with no service selector.
        let failures = ToolchainPinCheck.failures(pins: Self.pins,
                                                  reportedXcodeVersion: "26.6",
                                                  developerDirectory: Self.developerDirectory,
                                                  missingRuntimeHeadings: [],
                                                  serviceSelectedXcodeVersion: nil)

        // Then: nothing to compare, and nothing invented to compare against.
        #expect(failures.isEmpty)
    }
}
