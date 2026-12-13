//
//  ShowcaseCanvasSelectionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// Which canvases `armador showcase` runs for the platforms of the scheme it works on.
@Suite("Showcase — canvas selection by the scheme's platforms")
struct ShowcaseCanvasSelectionTests {
    @Test("all on an iOS-only scheme runs the iOS canvases and leaves out the Mac, naming it")
    func allLeavesOutMissingPlatform() throws {
        // Given: a scheme that builds for iOS only.
        // When: `all` is selected.
        let selection = ShowcaseCanvasSelection(argument: "all", scheme: "SampleApp", declared: [.iOS])

        // Then: every iOS canvas runs, the Mac canvas is left out, and one line says so and why.
        #expect(selection.canvases == ShowcaseCanvas.allCases.filter { $0.platform == .iOS })
        #expect(selection.leftOut == [.macOS])
        let line = try #require(selection.leftOutLine)
        #expect(line == "↷ showcase all: left out macos — scheme 'SampleApp' does not build for macos")
    }

    @Test("all on a macOS-only scheme leaves out every simulator canvas and names its platform once")
    func allOnMacOnly() throws {
        // Given: a scheme that builds for macOS only.
        // When: `all` is selected.
        let selection = ShowcaseCanvasSelection(argument: "all", scheme: "SampleApp", declared: [.macOS])

        // Then: only the Mac canvas runs, and the iOS platform is named once.
        #expect(selection.canvases == [.macOS])
        #expect(selection.leftOut.count == ShowcaseCanvas.allCases.count - 1)
        let line = try #require(selection.leftOutLine)
        #expect(line.hasSuffix("does not build for ios"))
    }

    @Test("all on a scheme with every canvas platform runs everything and logs nothing")
    func allWithEveryPlatform() {
        // Given: a scheme that builds for every platform a canvas runs on.
        // When: `all` is selected.
        let selection = ShowcaseCanvasSelection(argument: "all", scheme: "SampleApp", declared: [.iOS, .macOS])

        // Then: nothing is left out.
        #expect(selection.canvases == ShowcaseCanvas.allCases)
        #expect(selection.leftOut.isEmpty)
        #expect(selection.leftOutLine == nil)
    }

    @Test("a named canvas is kept whatever the scheme's platforms: the command refuses it before")
    func namedCanvasKept() {
        // Given: a scheme without macOS.
        // When: the Mac canvas is named.
        let selection = ShowcaseCanvasSelection(argument: "macos", scheme: "SampleApp", declared: [.iOS])

        // Then: the selection holds it and leaves nothing out; the refusal is `requireDeclared`'s.
        #expect(selection.canvases == [.macOS])
        #expect(selection.leftOut.isEmpty)
    }
}
