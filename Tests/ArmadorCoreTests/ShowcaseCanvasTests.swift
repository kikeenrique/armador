//
//  ShowcaseCanvasTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// The canvas set of `armador showcase`: each canvas a display in one orientation, the deprecated
/// pre-orientation names, the 1x size each promises, and how the orientation reaches the flow — the
/// `armador test` line and the `Showcase` plan's configurations.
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
    }

    @Test("the Showcase plan's orientation configurations pass the capture switch and their own orientation")
    func planConfigurationsCarryTheArguments() throws {
        // Given: Showcase.xctestplan, read through #filePath.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .deletingLastPathComponent() // tools
            .deletingLastPathComponent() // Projects
            .deletingLastPathComponent() // repository root
        let data = try Data(contentsOf: root.appendingPathComponent("Showcase.xctestplan"))
        let plan = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let configurations = try #require(plan["configurations"] as? [[String: Any]])

        // When: each configuration's launch arguments are read by name.
        var arguments: [String: [String]] = [:]
        for configuration in configurations {
            let name = try #require(configuration["name"] as? String)
            let options = configuration["options"] as? [String: Any] ?? [:]
            let entries = options["commandLineArgumentEntries"] as? [[String: Any]] ?? []
            arguments[name] = entries.compactMap { $0["argument"] as? String }
        }

        // Then: a configuration's arguments REPLACE the plan's defaults, so each orientation repeats
        // the capture switch; Window passes nothing of its own and inherits the switch.
        for orientation in ShowcaseOrientation.allCases {
            #expect(arguments[orientation.testPlanConfiguration] == [
                "-showcaseCaptures YES", "-showcaseOrientation \(orientation.rawValue)"
            ])
        }
        #expect(arguments["Window"]?.isEmpty == true, "Window must pass no argument of its own")
        #expect(Set(arguments.keys) == Set(ShowcaseCanvas.allCases.map(\.testPlanConfiguration)),
                "every configuration is some canvas's, and every canvas's exists")
    }
}
