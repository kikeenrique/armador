//
//  ShowcaseCanvasTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The canvas set of `armador showcase`: each canvas a display in one orientation, the deprecated
/// pre-orientation names, the 1x size each promises, and how the orientation reaches the flow — the
/// `armador test` line. An app's `Showcase` plan configurations are `armador check-test-plans`' to check.
@Suite("Showcase — canvas orientation, aliases, test line")
struct ShowcaseCanvasTests {
    // MARK: - Display and orientation

    @Test("each canvas is one display in one orientation, its name spelling both; the Mac in none",
          arguments: ShowcaseCanvas.allCases)
    func canvasIsDisplayAndOrientation(canvas: ShowcaseCanvas) {
        // Given: one canvas.
        // When: its display and orientation are read.
        // Then: the name is `<display>-<orientation>` and the title ends in the orientation; the Mac's
        // name is its display's and it has no orientation.
        if let orientation = canvas.orientation {
            #expect(canvas.rawValue == "\(canvas.display.rawValue)-\(orientation.rawValue)")
            #expect(canvas.title.hasSuffix(", \(orientation.rawValue)"), "the README title must name the orientation")
        } else {
            #expect(canvas == .macOS && canvas.display == .macOS, "only the Mac canvas has no orientation")
        }
    }

    @Test("every display that can turn has a canvas in each orientation")
    func everyDisplayInBothOrientations() {
        // Given: the displays with a default orientation (all but the Mac).
        let turnable = ShowcaseDisplay.allCases.filter { $0.defaultOrientation != nil }

        // When/Then: each has exactly one canvas per orientation.
        for display in turnable {
            let orientations = ShowcaseCanvas.allCases.filter { $0.display == display }.compactMap(\.orientation)
            #expect(Set(orientations) == Set(ShowcaseOrientation.allCases), "\(display.rawValue) lacks an orientation")
            #expect(orientations.count == ShowcaseOrientation.allCases.count)
        }
    }

    @Test("the plan configuration carries the orientation; the Mac selects Window, which passes none")
    func planConfigurationPerCanvas() {
        // Given/When/Then: one canvas per orientation and the Mac.
        #expect(ShowcaseCanvas.iPadLandscape.testPlanConfiguration == "Landscape")
        #expect(ShowcaseCanvas.duoInnerPortrait.testPlanConfiguration == "Portrait")
        #expect(ShowcaseCanvas.macOS.testPlanConfiguration == "Window")
    }

    @Test("the 1x picture size is the display's points turned to the canvas's orientation; the Mac has none")
    func pictureSizePerCanvas() {
        // Given/When/Then: each display in both orientations, the Duo inner natively landscape.
        #expect(ShowcaseCanvas.iPhonePortrait.pictureSize == ShowcasePictureSize(width: 402, height: 874))
        #expect(ShowcaseCanvas.iPhoneLandscape.pictureSize == ShowcasePictureSize(width: 874, height: 402))
        #expect(ShowcaseCanvas.iPadPortrait.pictureSize == ShowcasePictureSize(width: 1032, height: 1376))
        #expect(ShowcaseCanvas.iPadLandscape.pictureSize == ShowcasePictureSize(width: 1376, height: 1032))
        #expect(ShowcaseCanvas.duoCoverPortrait.pictureSize == ShowcasePictureSize(width: 466, height: 678))
        #expect(ShowcaseCanvas.duoCoverLandscape.pictureSize == ShowcasePictureSize(width: 678, height: 466))
        #expect(ShowcaseCanvas.duoInnerLandscape.pictureSize == ShowcasePictureSize(width: 951, height: 669))
        #expect(ShowcaseCanvas.duoInnerPortrait.pictureSize == ShowcasePictureSize(width: 669, height: 951))
        #expect(ShowcaseCanvas.macOS.pictureSize == nil)
        for canvas in ShowcaseCanvas.allCases {
            #expect(canvas.pictureSize?.orientation == canvas.orientation, "\(canvas.rawValue)'s size has the wrong shape")
        }
    }

    @Test("a capture's size in points is its pixels over the screen scale, to the nearest whole point")
    func pointSizeOfACapture() {
        // Given: the captures XCUIScreen returns — whole points on the iPhone, and on the Duo's inner
        // display one pixel short of its 2007×2853 framebuffer on each side.
        let iPhone = ShowcasePictureSize(width: 1206, height: 2622)
        let duoInnerPortrait = ShowcasePictureSize(width: 2006, height: 2852)
        let duoInnerLandscape = ShowcasePictureSize(width: 2852, height: 2006)

        // When/Then: each divides to its display's size in points, the Duo inner's 669×951, not 668×950.
        #expect(iPhone.downscaled(by: 3) == ShowcasePictureSize(width: 402, height: 874))
        #expect(duoInnerPortrait.downscaled(by: 3) == ShowcaseCanvas.duoInnerPortrait.pictureSize,
                "The Duo inner portrait capture does not divide to the display's points")
        #expect(duoInnerLandscape.downscaled(by: 3) == ShowcaseCanvas.duoInnerLandscape.pictureSize,
                "The Duo inner landscape capture does not divide to the display's points")
        #expect(iPhone.downscaled(by: 1) == iPhone, "A scale of 1 must leave the size as it is")
    }

    // MARK: - Selection and aliases

    @Test("`all` selects every canvas in order; an unknown name selects nothing")
    func selection() {
        // Given/When: the selections of `all`, one canvas and a typo.
        // Then: every canvas, that one, and none.
        #expect(ShowcaseCanvas.selection("all") == [
            .iPhonePortrait, .iPhoneLandscape, .iPadPortrait, .iPadLandscape,
            .duoCoverPortrait, .duoCoverLandscape, .duoInnerLandscape, .duoInnerPortrait, .macOS
        ])
        #expect(ShowcaseCanvas.selection("duo-inner-portrait") == [.duoInnerPortrait])
        #expect(ShowcaseCanvas.selection("ipad-pro").isEmpty)
    }

    @Test("each pre-orientation name runs the orientation that display showed; a canvas name is no alias",
          arguments: [
              ("iphone", ShowcaseCanvas.iPhonePortrait),
              ("duo-cover", .duoCoverPortrait),
              ("duo-inner", .duoInnerLandscape),
              ("ipad", .iPadPortrait)
          ])
    func deprecatedAliases(alias: String, canvas: ShowcaseCanvas) {
        // Given: an old canvas name.
        // When: it is resolved and selected.
        // Then: it names its replacement, and selecting it runs exactly that canvas.
        #expect(ShowcaseCanvas.deprecatedAlias(alias) == canvas)
        #expect(ShowcaseCanvas.selection(alias) == [canvas])
        #expect(ShowcaseCanvas.deprecatedAlias("macos") == nil, "macos is still a canvas, not an alias")
        #expect(ShowcaseCanvas.deprecatedAlias("ipad-portrait") == nil)
    }

    // MARK: - The test line and the plan

    @Test("the test line selects the Showcase plan, the canvas's configuration and the flow alone")
    func argumentAssembly() {
        // Given: an iPad landscape canvas and a Mac canvas, through the default route.
        // When: the `armador test` arguments are assembled.
        let iPad = ShowcaseFlowInvocation.testArguments(for: .iPadLandscape, route: .direct)
        let mac = ShowcaseFlowInvocation.testArguments(for: .macOS, route: .direct)

        // Then: the platform and scheme lead, the label names the canvas, and the configuration is the
        // orientation's — the plan offers both orientations and the line picks one.
        #expect(iPad == [
            "ios", "ExampleApp-Tests", "--label", "Showcase-ipad-landscape", "--xcodebuild=direct",
            "-testPlan", "Showcase", "-only-test-configuration", "Landscape",
            "-only-testing:ApplicationUITests/ShowcaseUITests"
        ])
        #expect(mac.first == "macos")
        #expect(mac.contains("Window"))
        #expect(!iPad.contains("--device") && !mac.contains("--device"))
        #expect(ShowcaseFlowInvocation.resultLabel(for: .iPadLandscape) == "Showcase-ipad-landscape")
    }

    @Test("a Duo canvas passes its display as --device, so the flow sets the hinge, and its files take the suffix")
    func duoCanvasPassesItsDevice() {
        // Given: the Duo's cover landscape canvas, through the default route.
        // When: its `armador test` arguments and result label are assembled.
        let cover = ShowcaseFlowInvocation.testArguments(for: .duoCoverLandscape, route: .direct)

        // Then: `--device duo-cover` follows the label, and the files carry armador's device suffix.
        #expect(cover == [
            "ios", "ExampleApp-Tests", "--label", "Showcase-duo-cover-landscape", "--device", "duo-cover",
            "--xcodebuild=direct", "-testPlan", "Showcase", "-only-test-configuration", "Landscape",
            "-only-testing:ApplicationUITests/ShowcaseUITests"
        ])
        #expect(ShowcaseFlowInvocation.resultLabel(for: .duoCoverLandscape) == "Showcase-duo-cover-landscape-DuoCover")
        #expect(ShowcaseFlowInvocation.device(for: .duoInnerPortrait) == .duoInner)
    }
}
