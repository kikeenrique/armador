//
//  ShowcaseTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// The pure half of `armador showcase`: which device each canvas runs on, where its run folder goes,
/// which attachments are state screenshots, and how the Capture Index row is kept current.
@Suite("Showcase — canvases, run folders, attachments, index")
struct ShowcaseTests {
    private let environment = [
        "SIM_DEVICE_TYPE_IOS": "iPhone 18 Pro",
        "SIM_DEVICE_IOS": "iPhone 18 Pro (exampleapp-1-first)",
        "SIM_DEVICE_TYPE_DUO": "iPhone Duo",
        "SIM_DEVICE_TYPE_IPAD": "iPad Pro 13-inch (M5)",
        "WORKTREE_TAG": "exampleapp-1-first"
    ]

    // MARK: - Canvas → device

    @Test("the canonical iPhone and the Mac change nothing in the environment")
    func canonicalCanvasesNeedNoOverride() throws {
        // Given/When: the overrides for the two canvases that use the environment as it stands.
        let iPhone = try ShowcaseSimulatorEnvironment.overrides(for: .iPhoneLandscape, environment: environment)
        let mac = try ShowcaseSimulatorEnvironment.overrides(for: .macOS, environment: environment)

        // Then: neither swaps the device, so the iPhone canvas runs on the snapshot device itself.
        #expect(iPhone.isEmpty, "the iPhone canvas must keep the canonical SIM_DEVICE_* pair")
        #expect(mac.isEmpty, "the Mac has no simulator to override")
    }

    @Test("every Duo canvas runs on this worktree's Duo, named by mise.toml's per-worktree rule",
          arguments: [ShowcaseCanvas.duoCoverPortrait, .duoCoverLandscape, .duoInnerLandscape, .duoInnerPortrait])
    func duoCanvasesSwapTheDevice(canvas: ShowcaseCanvas) throws {
        // Given: an environment carrying the Duo's model variable and the worktree tag.
        // When: the overrides for a Duo canvas are computed.
        let overrides = try ShowcaseSimulatorEnvironment.overrides(for: canvas, environment: environment)

        // Then: the model comes from SIM_DEVICE_TYPE_DUO and the name is `<model> (<tag>)`.
        #expect(overrides == [
            "SIM_DEVICE_TYPE_IOS": "iPhone Duo",
            "SIM_DEVICE_IOS": "iPhone Duo (exampleapp-1-first)"
        ])
    }

    @Test("both iPad canvases read their model from SIM_DEVICE_TYPE_IPAD",
          arguments: [ShowcaseCanvas.iPadPortrait, .iPadLandscape])
    func iPadCanvasSwapsTheDevice(canvas: ShowcaseCanvas) throws {
        // Given/When: an iPad canvas's overrides.
        let overrides = try ShowcaseSimulatorEnvironment.overrides(for: canvas, environment: environment)

        // Then: the iPad model and its worktree-suffixed name.
        #expect(overrides["SIM_DEVICE_TYPE_IOS"] == "iPad Pro 13-inch (M5)")
        #expect(overrides["SIM_DEVICE_IOS"] == "iPad Pro 13-inch (M5) (exampleapp-1-first)")
    }

    @Test("a canvas whose model variable is unset fails with the variable's name, outside mise run")
    func missingModelVariableFails() {
        // Given: an environment without SIM_DEVICE_TYPE_DUO.
        var bare = environment
        bare["SIM_DEVICE_TYPE_DUO"] = nil

        // When/Then: the Duo overrides throw the same diagnostic every destination read gives.
        #expect(throws: BuildDestinationError.missing(variable: "SIM_DEVICE_TYPE_DUO")) {
            try ShowcaseSimulatorEnvironment.overrides(for: .duoCoverPortrait, environment: bare)
        }
    }

    @Test("only the Duo canvases set a fold, cover closed and inner open, and only they turn before launch")
    func hingePoses() {
        // Given/When/Then: each canvas's pose, the display it must leave active, and who turns it.
        #expect(ShowcaseCanvas.duoCoverLandscape.hingePose == .closed)
        #expect(ShowcaseCanvas.duoInnerPortrait.hingePose == .open)
        #expect(ShowcaseCanvas.iPhoneLandscape.hingePose == nil)
        #expect(ShowcaseCanvas.iPadLandscape.hingePose == nil)
        #expect(ShowcaseHingePose.closed.activeDisplayRole == "cover")
        #expect(ShowcaseHingePose.open.activeDisplayRole == "inner")
        let turnedByArmador = ShowcaseDisplay.allCases.filter(\.turnsBeforeLaunch)
        #expect(turnedByArmador == [.duoCover, .duoInner],
                "armador turns \(turnedByArmador); the flow turns every other device itself")
    }

    // MARK: - Appearance

    @Test("--appearance becomes `simctl ui`'s `<udid> appearance <value>`, and light is the default spelling",
          arguments: ShowcaseAppearance.allCases)
    func appearancePinsTheSimulator(appearance: ShowcaseAppearance) {
        // Given: one of the two appearances the flag accepts.
        // When: the `simctl ui` arguments that pin it on a device are built.
        let arguments = appearance.simctlUIArguments(udid: "<udid>")

        // Then: they name the device and the appearance as simctl spells it.
        #expect(arguments == ["<udid>", "appearance", appearance.rawValue])
        #expect(ShowcaseAppearance(rawValue: "light") == .light, "the flag's default must parse")
    }

    @Test("the README states the pinned appearance on a simulator canvas and none on the Mac")
    func readmeStatesTheAppearance() {
        // Given: a Duo run pinned to dark, and a Mac run that pins nothing.
        let duo = ShowcaseReadme(capture: ShowcaseCapture(canvas: .duoInnerLandscape, date: "2026-11-02"),
                                 device: "iPhone Duo, iOS 27.2",
                                 pose: "open, inner display active at 180°",
                                 appearance: .dark,
                                 native: false,
                                 screenshots: [])
        let mac = ShowcaseReadme(capture: ShowcaseCapture(canvas: .macOS, date: "2026-11-02"),
                                 device: "this Mac",
                                 pose: nil,
                                 appearance: nil,
                                 native: false,
                                 screenshots: [])

        // When/Then: only the simulator run carries the line.
        #expect(duo.text.contains("- **Appearance:** dark, pinned before launch"))
        #expect(!mac.text.contains("Appearance"))
    }

    // MARK: - Resolution

    @Test("the @1x pictures divide by the device's screen scale: 3 on the iPhone and Duo, 2 on the iPad, the host's on the Mac")
    func screenScalePerCanvas() {
        // Given/When/Then: each canvas's scale; the Mac has none here — it is read from the host at run time.
        #expect(ShowcaseCanvas.iPhoneLandscape.screenScale == 3)
        #expect(ShowcaseCanvas.duoCoverPortrait.screenScale == 3)
        #expect(ShowcaseCanvas.duoInnerPortrait.screenScale == 3)
        #expect(ShowcaseCanvas.iPadLandscape.screenScale == 2)
        #expect(ShowcaseCanvas.macOS.screenScale == nil)
    }

    @Test("the README names the resolution: 1x by default with the native export's path, native under --native",
          arguments: [false, true])
    func readmeStatesTheResolution(native: Bool) {
        // Given: an iPad run written with or without --native.
        let readme = ShowcaseReadme(capture: ShowcaseCapture(canvas: .iPadLandscape, date: "2026-11-02"),
                                    device: "iPad Pro 13-inch (M5), iOS 27.2",
                                    pose: nil,
                                    appearance: .light,
                                    native: native,
                                    screenshots: [])

        // When/Then: the default points at the native export and the flag; --native says it is native.
        if native {
            #expect(readme.text.contains("- **Resolution:** native, written with `--native`"))
        } else {
            #expect(readme.text.contains("""
            - **Resolution:** 1x (native in `build/Showcase-ipad-landscape-attachments/`; `--native` for the store)
            """))
        }
    }

    // MARK: - Pose confirmation

    @Test("axe's posture JSON confirms the pose by the active display's role, the turn by its interface")
    func postureMatchesPose() throws {
        // Given: a trimmed `axe posture --json` of an unfolded Duo turned so the inner display is portrait.
        let json = """
        { "activeDisplay": { "active": true, "role": "inner", "id": 3, "interfaceOrientation": "portrait" },
          "hingeAngle": 180, "udid": "<udid>" }
        """

        // When: it is decoded.
        let posture = try ShowcasePosture.decode(json)

        // Then: it is the open pose and not the closed one, and portrait, not landscape.
        #expect(posture.hingeAngle == 180)
        #expect(posture.matches(.open))
        #expect(!posture.matches(.closed))
        #expect(posture.matches(ShowcaseOrientation.portrait))
        #expect(!posture.matches(ShowcaseOrientation.landscape))
    }

    @Test("the README title and canvas line name the orientation")
    func readmeNamesTheOrientation() {
        // Given: an iPad landscape run.
        let readme = ShowcaseReadme(capture: ShowcaseCapture(canvas: .iPadLandscape, date: "2026-11-02"),
                                    device: "iPad Pro 13-inch (M5), iOS 27.2",
                                    pose: nil,
                                    appearance: .light,
                                    native: false,
                                    screenshots: [])

        // When/Then: the title and the canvas line both say landscape, with the 1x size.
        #expect(readme.text.hasPrefix("# Showcase: iPad, landscape, 2026-11-02"))
        #expect(readme.text.contains("- **Canvas:** `ipad-landscape` — iPad, landscape, 1376×1032 at 1x"))
    }

    // MARK: - Run folder

    @Test("the run folder is <platform>/showcase-<canvas> under the design captures folder, whatever the day")
    func runFolderNaming() {
        // Given: a Duo cover run, a Mac run, and a Duo cover run on another day.
        let duo = ShowcaseCapture(canvas: .duoCoverLandscape, date: "2026-11-02")
        let mac = ShowcaseCapture(canvas: .macOS, date: "2026-11-02")
        let laterDuo = ShowcaseCapture(canvas: .duoCoverLandscape, date: "2026-11-04")

        // When/Then: each lands in its platform folder, named by canvas only — orientation included — so
        // a later run of the same canvas overwrites the same folder.
        #expect(duo.folderName == "showcase-duo-cover-landscape")
        #expect(duo.directory == "documentation/design/current/ios/showcase-duo-cover-landscape")
        #expect(duo.screenshotsDirectory
            == "documentation/design/current/ios/showcase-duo-cover-landscape/screenshots")
        #expect(mac.indexRelativeDirectory == "macos/showcase-macos")
        #expect(laterDuo.directory == duo.directory, "the day must not reach the folder name")
    }

    @Test("the date stamp is the day in the given zone, zero-padded, and --date accepts only that shape")
    func dateStamp() throws {
        // Given: an instant half an hour before midnight UTC, which is already the next day in Madrid.
        let date = Date(timeIntervalSince1970: 1_772_667_000)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let madrid = try #require(TimeZone(identifier: "Europe/Madrid"))

        // When/Then: each zone files it under its own day; a slash date is refused.
        #expect(ShowcaseCapture.dateStamp(date, timeZone: utc) == "2026-03-04")
        #expect(ShowcaseCapture.dateStamp(date, timeZone: madrid) == "2026-03-05")
        #expect(ShowcaseCapture.isDateStamp("2026-11-02"))
        #expect(!ShowcaseCapture.isDateStamp("2026/11/02"))
    }

    // MARK: - Attachments

    @Test("only NN-state attachments are screenshots, ordered by state, the later of two winning")
    func manifestPicksStateScreenshots() throws {
        // Given: an export manifest with two states (one attached twice) and a non-state dump.
        let manifest = """
        [ { "testIdentifier": "ShowcaseUITests/test03Detail()", "attachments": [
            { "exportedFileName": "B.png", "suggestedHumanReadableName": "03-item-detail_0_AAAA.png",
              "isAssociatedWithFailure": false, "timestamp": 10 },
            { "exportedFileName": "C.png", "suggestedHumanReadableName": "03-item-detail_0_BBBB.png",
              "isAssociatedWithFailure": false, "timestamp": 20 },
            { "exportedFileName": "D.txt", "suggestedHumanReadableName": "Debug description_0_CCCC.txt",
              "isAssociatedWithFailure": true, "timestamp": 30 } ] },
          { "testIdentifier": "ShowcaseUITests/test01Idle()", "attachments": [
            { "exportedFileName": "A.png", "suggestedHumanReadableName": "01-idle-places_0_DDDD.png",
              "isAssociatedWithFailure": false, "timestamp": 5 } ] } ]
        """

        // When: the screenshots are read off it.
        let screenshots = try ShowcaseAttachmentManifest.screenshots(fromManifest: Data(manifest.utf8))

        // Then: two states in NN order, the second attachment of 03 kept, the dump left out.
        #expect(screenshots == [
            ShowcaseScreenshot(state: "01-idle-places", exportedFileName: "A.png"),
            ShowcaseScreenshot(state: "03-item-detail", exportedFileName: "C.png")
        ])
        #expect(screenshots.first?.fileName == "01-idle-places.png")
    }

    // MARK: - Capture Index

    @Test("the index row is appended after the table, then refreshed in place on a re-run")
    func indexUpsert() throws {
        // Given: an index page with one existing row and prose after the table.
        let page = """
        # Current Design Captures

        ## Capture Index

        | Platform | Date | Scenario | Screenshots | Notes |
        | --- | --- | --- | ---: | --- |
        | iOS | 2026-05-23 | [Full flow](ios/2026-05-23-full-flow/README.md) | 26 | Map. |

        ## Structure
        """
        let capture = ShowcaseCapture(canvas: .iPhonePortrait, date: "2026-11-02")
        let first = ShowcaseCaptureIndex.row(for: capture, screenshotCount: 5, device: "iPhone 18 Pro, iOS 27.2")

        // When: the row is added, then a re-run of the same folder adds a row with a new count.
        let added = try #require(ShowcaseCaptureIndex.upsert(row: first, for: capture, in: page))
        let second = ShowcaseCaptureIndex.row(for: capture, screenshotCount: 6, device: "iPhone 18 Pro, iOS 27.2")
        let refreshed = try #require(ShowcaseCaptureIndex.upsert(row: second, for: capture, in: added))

        // Then: the row sits right after the existing one, and the re-run replaced it rather than
        // adding a second.
        let lines = refreshed.components(separatedBy: "\n")
        #expect(lines[6].hasPrefix("| iOS | 2026-05-23"))
        #expect(lines[7] == second)
        #expect(lines[8].isEmpty, "the prose after the table must stay separated from it")
        #expect(refreshed.components(separatedBy: "ios/showcase-iphone-portrait/README.md").count == 2,
                "a re-run must refresh its row, not add another")
    }

    @Test("a run of the same canvas on a later day replaces the canvas's row and carries the new day")
    func indexUpsertLaterDay() throws {
        // Given: an index page that already holds an iPhone portrait row from an earlier day.
        let earlier = ShowcaseCapture(canvas: .iPhonePortrait, date: "2026-11-02")
        let page = """
        ## Capture Index

        | Platform | Date | Scenario | Screenshots | Notes |
        | --- | --- | --- | ---: | --- |
        \(ShowcaseCaptureIndex.row(for: earlier, screenshotCount: 5, device: "iPhone 18 Pro, iOS 27.2"))
        """

        // When: the same canvas runs again on a later day.
        let later = ShowcaseCapture(canvas: .iPhonePortrait, date: "2026-11-04")
        let row = ShowcaseCaptureIndex.row(for: later, screenshotCount: 6, device: "iPhone 18 Pro, iOS 27.2")
        let updated = try #require(ShowcaseCaptureIndex.upsert(row: row, for: later, in: page))

        // Then: the one data row is the later run's, its Date column the later day.
        let rows = updated.components(separatedBy: "\n").filter { $0.hasPrefix("| iOS") }
        #expect(rows == [row], "the later run must replace the earlier row, not sit beside it")
        #expect(row.hasPrefix("| iOS | 2026-11-04 | [Showcase: "))
        #expect(!updated.contains("2026-11-02"), "the earlier day must be gone from the index")
    }

    @Test("a page without a Capture Index table is refused, not rewritten")
    func indexWithoutTable() {
        // Given: a page with no Capture Index heading.
        let capture = ShowcaseCapture(canvas: .iPadPortrait, date: "2026-11-02")
        let row = ShowcaseCaptureIndex.row(for: capture, screenshotCount: 6, device: "iPad")

        // When/Then: the upsert answers nil.
        #expect(ShowcaseCaptureIndex.upsert(row: row, for: capture, in: "# Captures\n") == nil)
    }
}
