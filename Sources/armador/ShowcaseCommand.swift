//
//  ShowcaseCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador showcase` — photographs the shipped app on one canvas (or every canvas) through the
/// `ShowcaseUITests` flow, and writes the pictures as a capture run under
/// `documentation/design/current/` (specs/build-and-commands.md § Run, screenshot, inspect).
///
/// The pictures are artifacts, not assertions: the map is live MapKit, so they are compared by eye and
/// the snapshot corpora stay the strict guards.
struct ShowcaseCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "showcase",
        abstract: "Run the Showcase UI flow on a canvas and write its screenshots to documentation/design/current/.",
        discussion: """
        Canvases: \(ShowcaseCanvas.allCases.map(\.rawValue).joined(separator: " | ")) | all. A simulator \
        canvas is a display, on iOS in one orientation: it boots this worktree's device of the canvas's model \
        (mise.toml [env]). On iOS the flow turns the device with `XCUIDevice.orientation` after launch, for the \
        iPhone Duo it also sets the display with `XCUIDevice.hinge`, and the status bar is overridden for the \
        run. On iOS and tvOS the system appearance is pinned (--appearance, light unless typed). `all` runs every \
        canvas of a platform the default scheme builds for, in turn, and keeps going past a failed one; \
        it names the canvases it leaves out. The pre-orientation names iphone, duo-cover, \
        duo-inner and ipad are deprecated aliases: each prints its new name and runs it.
        """
    )

    @Argument(help: "Canvas: \(ShowcaseCanvas.allCases.map(\.rawValue).joined(separator: " | ")) | all.")
    var canvas: String

    /// The run's day, shown in the README title and the Capture Index row; the folder name carries none.
    @Option(
        name: .long,
        help: "The capture day, YYYY-MM-DD, for the README title and the index row (default: today, this machine's zone)."
    )
    var date: String?

    /// The simulator's system appearance for the run; a device otherwise keeps whatever it was last given.
    @Option(
        name: .long,
        help: """
        System appearance an iOS or tvOS simulator is pinned to: light | dark (default: light; macOS keeps the \
        host's, and visionOS has no dark appearance, so nothing is pinned there).
        """
    )
    var appearance: ShowcaseAppearance = .light

    /// Native-resolution pictures in the run folder instead of @1x — for the App Store showcase.
    @Flag(
        name: .long,
        help: "Write native-resolution pictures into the run folder instead of @1x (for the store); tvOS and visionOS always do."
    )
    var native = false

    /// How the test line reaches xcodebuild, as on `armador test`.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.testHelp)
    var route: XcodebuildRoute = .testDefault

    func validate() throws {
        guard !ShowcaseCanvas.selection(canvas).isEmpty else {
            let names = ShowcaseCanvas.allCases.map(\.rawValue).joined(separator: ", ")
            throw ValidationError("unknown canvas '\(canvas)' — use one of \(names), or all")
        }
        // One named canvas only: `all` leaves out the canvases of a platform the scheme lacks
        // (`ShowcaseCanvasSelection`) and reports the ones that fail.
        if canvas != "all", let named = ShowcaseCanvas.selection(canvas).first {
            try named.platform.requireDeclared()
        }
        if let date, !ShowcaseCapture.isDateStamp(date) {
            throw ValidationError("--date '\(date)' is not YYYY-MM-DD")
        }
    }

    func run() async throws {
        let (scheme, declared) = try ReleaseCore.Platform.declared()
        let selection = ShowcaseCanvasSelection(argument: canvas, scheme: scheme, declared: declared)
        if let line = selection.leftOutLine {
            ArmadorLog.output.info("\(line)")
        }
        let canvases = selection.canvases
        if let replacement = ShowcaseCanvas.deprecatedAlias(canvas) {
            ArmadorLog.diagnostics.warning("""
            ⚠︎ canvas '\(canvas)' is deprecated: orientation is part of the canvas now — running \
            '\(replacement.rawValue)'
            """)
        }
        let day = date ?? ShowcaseCapture.dateStamp(Date())
        var failed: [String] = []
        // One canvas failing does not stop the others: each run folder stands alone.
        for canvas in canvases {
            ArmadorLog.output.info("▶ showcase: \(canvas.rawValue) (\(canvas.title))")
            do {
                try await ShowcaseRun(canvas: canvas, date: day, appearance: appearance, native: native, route: route).perform()
            } catch {
                ArmadorLog.diagnostics.error("✗ showcase \(canvas.rawValue): \(error)")
                failed.append(canvas.rawValue)
            }
        }
        guard failed.isEmpty else {
            ArmadorLog.diagnostics.error("✗ showcase failed on: \(failed.joined(separator: ", "))")
            throw ExitCode(1)
        }
    }
}
