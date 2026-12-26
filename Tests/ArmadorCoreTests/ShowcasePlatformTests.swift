//
//  ShowcasePlatformTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

/// What `armador showcase` does by platform: the device it boots, the settings it gives a simulator, how it
/// scales a picture and where it files it. tvOS and visionOS run on a simulator that has no orientation.
@Suite("Showcase — what each platform's canvases get")
struct ShowcasePlatformTests {
    @Test("the tvOS and visionOS canvases run on the device their platform's other commands do", arguments: [
        (ShowcaseCanvas.tvOS, "SIM_DEVICE_TYPE_TVOS", "Apple TV 4K (3rd generation)"),
        (.visionOS, "SIM_DEVICE_TYPE_VISIONOS", "Apple Vision Pro")
    ])
    func platformDevice(canvas: ShowcaseCanvas, variable: String, model: String) throws {
        // Given: an environment that names the device and the runtime of both platforms.
        let environment = [
            "SIM_DEVICE_TYPE_TVOS": "Apple TV 4K (3rd generation)",
            "SIM_DEVICE_TVOS": "Apple TV 4K (3rd generation) (exampleapp-1-first)",
            "SIM_OS_VERSION_TVOS": "26.4",
            "SIM_DEVICE_TYPE_VISIONOS": "Apple Vision Pro",
            "SIM_DEVICE_VISIONOS": "Apple Vision Pro (exampleapp-1-first)",
            "SIM_OS_VERSION": "27.2",
            "WORKTREE_TAG": "exampleapp-1-first"
        ]

        // When: the canvas's overrides and its platform's simulator are read.
        let overrides = try ShowcaseSimulatorEnvironment.overrides(for: canvas, environment: environment)
        let target = try SimulatorList.target(for: canvas.platform, environment: environment)

        // Then: the iOS pair is left alone, and the device is the platform's, of the model the canvas names.
        #expect(overrides.isEmpty, "a tvOS or visionOS model must never reach the iOS simulator's variables")
        #expect(canvas.deviceTypeVariable == variable)
        #expect(target.device == "\(model) (exampleapp-1-first)")
        #expect(target.deviceType == model)
    }

    @Test("the status bar is overridden on iOS only, and the appearance pinned on iOS and tvOS",
          arguments: ShowcaseCanvas.allCases)
    func simulatorSettings(canvas: ShowcaseCanvas) {
        // Given/When/Then: each canvas's two settings follow its platform.
        #expect(canvas.overridesStatusBar == (canvas.platform == .iOS))
        #expect(canvas.pinsAppearance == [.iOS, .tvOS].contains(canvas.platform))
    }

    @Test("a picture is divided by the device's scale, the Mac's by the host's, and one of unknown scale is kept native")
    func pictureDivisor() {
        // Given: a host display of scale 2.
        // When/Then: an unknown simulator scale is never taken for the host's.
        #expect(ShowcaseCanvas.iPhonePortrait.pictureDivisor(native: false, hostScale: 2) == 3)
        #expect(ShowcaseCanvas.macOS.pictureDivisor(native: false, hostScale: 2) == 2)
        #expect(ShowcaseCanvas.tvOS.pictureDivisor(native: false, hostScale: 2) == 1)
        #expect(ShowcaseCanvas.visionOS.pictureDivisor(native: false, hostScale: 2) == 1)
        for canvas in ShowcaseCanvas.allCases {
            #expect(canvas.pictureDivisor(native: true, hostScale: 2) == 1, "--native divides nothing")
            #expect(canvas.keepsNativePictures == [.tvOS, .visionOS].contains(canvas))
        }
    }

    @Test("the README of a tvOS and of a visionOS run states only what was done to the simulator",
          arguments: [ShowcaseCanvas.tvOS, .visionOS])
    func readme(canvas: ShowcaseCanvas) {
        // Given: a run asked for dark, without --native.
        let readme = ShowcaseReadme(capture: ShowcaseCapture(canvas: canvas, date: "2026-11-02"),
                                    device: "a simulator",
                                    pose: nil,
                                    appearance: .dark,
                                    native: false,
                                    screenshots: [])

        // When: its text is written.
        let text = readme.text

        // Then: no turn, no status bar and no 1x size; the appearance only where it was pinned; the
        // pictures are native, and the page says why.
        #expect(text.contains("- **Canvas:** `\(canvas.rawValue)` — \(canvas.title)\n"))
        #expect(!text.contains("Orientation"))
        #expect(!text.contains("Status bar"))
        #expect(text.contains("- **Appearance:** dark, pinned before launch") == (canvas == .tvOS))
        #expect(text.contains("- **Resolution:** native, with or without `--native`"))
    }

    @Test("each platform's canvases have a folder and an index title of their own", arguments: [
        (ShowcaseCanvas.iPadLandscape, "ios/showcase-ipad-landscape", "| iOS |"),
        (.macOS, "macos/showcase-macos", "| macOS |"),
        (.tvOS, "tvos/showcase-tvos", "| tvOS |"),
        (.visionOS, "visionos/showcase-visionos", "| visionOS |")
    ])
    func folderAndTitle(canvas: ShowcaseCanvas, folder: String, title: String) {
        // Given: a run on one canvas.
        let capture = ShowcaseCapture(canvas: canvas, date: "2026-11-02")

        // When: its index row is written.
        let row = ShowcaseCaptureIndex.row(for: capture, screenshotCount: 5, device: "a device")

        // Then: the folder and the first column are the platform's.
        #expect(capture.indexRelativeDirectory == folder)
        #expect(row.hasPrefix(title))
    }
}
