//
//  MacSnapshotPreflightTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("MacSnapshotPreflight")
struct MacSnapshotPreflightTests {
    /// A usable Mac whose main display has the given scale.
    private static func conditions(scale: Double?) -> MacUITestConditions {
        MacUITestConditions(userName: "runner",
                            consoleUserName: "runner",
                            hasGUISession: true,
                            sessionOnConsole: true,
                            screenLocked: false,
                            onlineDisplays: 1,
                            awakeDisplays: 1,
                            mainDisplayScale: scale)
    }

    // MARK: - Which runs it guards

    @Test("a macOS run of the Snapshot plan or of a snapshot target is guarded, a recording one too", arguments: [
        ["-testPlan", "Snapshot"],
        ["-testPlan", "Snapshot", "-only-testing:DesignSystemSnapshotTests"],
        ["-only-testing:DesignSystemSnapshotTests/ButtonSnapshotTests"],
        ["-only-testing", "DesignSystemSnapshotTests"]
    ])
    func macOSSnapshotRunApplies(arguments: [String]) {
        // Given: a line that runs snapshot tests on the Mac; the record mode is no part of the decision.
        // When/Then: the preflight runs before it.
        #expect(MacSnapshotPreflight.applies(platform: .macOS, runsTests: true, arguments: arguments))
    }

    @Test("a build-for-testing run and the other plans are not guarded")
    func otherMacRunsDoNotApply() {
        // Given/When/Then: building only draws nothing.
        #expect(!MacSnapshotPreflight.applies(platform: .macOS, runsTests: false, arguments: ["-testPlan", "Snapshot"]))
        // The other plans compare no Mac pictures.
        for plan in ["Logic", "Accessibility", "UITests", "OnRequest"] {
            #expect(!MacSnapshotPreflight.applies(platform: .macOS, runsTests: true, arguments: ["-testPlan", plan]))
        }
        #expect(!MacSnapshotPreflight.applies(platform: .macOS, runsTests: true, arguments: []))
    }

    @Test("a simulator platform is never guarded", arguments: Platform.allCases.filter { $0 != .macOS })
    func simulatorsDoNotApply(platform: Platform) {
        // Given/When/Then: a simulator has its own scale, whatever this Mac's display is.
        #expect(!MacSnapshotPreflight.applies(platform: platform, runsTests: true, arguments: ["-testPlan", "Snapshot"]))
    }

    // MARK: - The verdict

    @Test("a main display of scale 1 is a warning and a run, with what to do and what not to keep")
    func singleScaleWarns() {
        // Given: a main display that draws one pixel per point.
        let conditions = Self.conditions(scale: 1)

        // When: the verdict is taken.
        let verdict = MacSnapshotPreflight.verdict(for: conditions)

        // Then: the run goes on, warned about what was found, what to do and what a recording is worth.
        #expect(verdict == .readyWithWarning("preflight: the main display's scale is 1, one pixel per point — the run goes on, "
                + "and pictures may come out blurred against references in 2x pixels (connect a Retina display, or select "
                + "a 2x resolution, and make it the main display); do not keep a reference recorded here unless it was checked"))
        #expect(MacUITestPreflight.exitCode(for: [verdict]) == 0)
    }

    @Test("a main display of scale 2 or more is ready", arguments: [2, 3] as [Double])
    func retinaScalePasses(scale: Double) {
        // Given/When: the verdict on a Retina main display.
        let verdict = MacSnapshotPreflight.verdict(for: Self.conditions(scale: scale))

        // Then: the run goes on, and the line names the scale.
        #expect(verdict == .ready("preflight: ok — the main display's scale is \(Int(scale))"))
    }

    @Test("a scale that could not be read is a warning and a run")
    func unknownScaleWarns() {
        // Given/When: the verdict on a Mac whose main display has no mode to read.
        let verdict = MacSnapshotPreflight.verdict(for: Self.conditions(scale: nil))

        // Then: the run goes on, warned about what a red could mean.
        #expect(verdict == .readyWithWarning("preflight: the main display's scale is unknown — the run goes on, "
                + "and pictures blurred against their references mean the scale was 1"))
        #expect(MacUITestPreflight.exitCode(for: [verdict]) == 0)
    }

    // MARK: - The standalone command

    @Test("test-preflight names a snapshot run that would go on with a warning, and why")
    func standaloneNotice() {
        // Given/When: the notice for each scale.
        let single = MacSnapshotPreflight.standaloneNotice(for: Self.conditions(scale: 1))
        let unknown = MacSnapshotPreflight.standaloneNotice(for: Self.conditions(scale: nil))
        let retina = MacSnapshotPreflight.standaloneNotice(for: Self.conditions(scale: 2))

        // Then: a scale of 1 and an unknown one are said, and a Retina display adds nothing.
        #expect(single == "preflight: the main display's scale is 1, one pixel per point, so a macOS Snapshot run would go on "
            + "with a warning, and pictures may come out blurred against references in 2x pixels (connect a Retina display, "
            + "or select a 2x resolution, and make it the main display)")
        #expect(unknown == "preflight: the main display's scale is unknown, so a macOS Snapshot run would go on with a warning")
        #expect(retina == nil)
    }

    // MARK: - The scale

    @Test("a display's scale is its mode's pixels over its points, unknown for an empty mode")
    func displayScale() {
        // Given/When/Then: a mode's width in points and in pixels gives their ratio.
        #expect(MacUITestConditions.displayScale(points: 2056, pixels: 4112) == 2)
        #expect(MacUITestConditions.displayScale(points: 2016, pixels: 2016) == 1)
        // A mode with no width describes no display, so its scale is unknown rather than 0 or infinite.
        #expect(MacUITestConditions.displayScale(points: 0, pixels: 4112) == nil)
        #expect(MacUITestConditions.displayScale(points: 2056, pixels: 0) == nil)
    }
}
