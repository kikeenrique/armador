//
//  ShowcaseReadme.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The `README.md` of one showcase capture run: what was photographed, on what, and the pictures.
public struct ShowcaseReadme: Equatable, Sendable {
    public let capture: ShowcaseCapture
    /// The device model and OS the run used (`iPhone 18 Pro, iOS 27.2`; `this Mac, macOS 27.0`).
    public let device: String
    /// The iPhone Duo's pose, when the canvas has one (`cover display active, set by the flow with
    /// XCUIDevice.hinge`).
    public let pose: String?
    /// The appearance `--appearance` asked for; stated only for a canvas that is pinned to it
    /// (``ShowcaseCanvas/pinsAppearance``).
    public let appearance: ShowcaseAppearance?
    /// Whether the pictures are the native captures rather than @1x.
    public let native: Bool
    public let screenshots: [ShowcaseScreenshot]
    /// The modules folder, relative to the repository root, the flow's path is named under.
    public let modulesDirectory: String
    /// The app's module (the default scheme's app target), whose UI tests hold the flow.
    public let appModule: String

    /// The README's resolution line: where the other resolution is, and how to get it.
    public var resolution: String {
        guard !capture.canvas.keepsNativePictures else {
            return "native, with or without `--native`: armador does not know this display's scale, so it makes no 1x"
        }
        let export = "`build/\(ShowcaseFlowInvocation.resultLabel(for: capture.canvas))-attachments/`"
        return native
            ? "native, written with `--native` (the default is 1x, to keep the repository small)"
            : "1x (native in \(export); `--native` for the store)"
    }

    /// The README's Markdown.
    public var text: String {
        var lines = [
            "# Showcase: \(capture.canvas.title), \(capture.date)",
            "",
            """
            Written by `mise run showcase \(capture.canvas.rawValue)`: the `ShowcaseUITests` flow \
            (`\(modulesDirectory)/\(appModule)/UITests/UserFlows/`) run through the `Showcase` test plan, one \
            screenshot per state, exported from the result bundle.
            """,
            "",
            "- **Canvas:** `\(capture.canvas.rawValue)` — \(capture.canvas.title)"
                + (capture.canvas.pictureSize.map { ", \($0) at 1x" } ?? ""),
            "- **Device:** \(device)"
        ]
        if let pose {
            lines.append("- **Pose:** \(pose)")
        }
        if let orientation = capture.canvas.orientation {
            lines.append("- **Orientation:** \(orientation.rawValue), turned by the flow with `XCUIDevice` after each launch")
        }
        lines.append("- **Resolution:** \(resolution)")
        if capture.canvas.pinsAppearance, let appearance {
            lines.append("- **Appearance:** \(appearance.rawValue), pinned before launch")
        }
        if capture.canvas.overridesStatusBar {
            lines.append("- **Status bar:** overridden to 09:41 on Tuesday 9 January 2007, full battery, full signal")
        }
        lines += [
            "",
            """
            These are artifacts, not assertions: the map is live MapKit, so two runs never match pixel for \
            pixel. Compare them by eye; the snapshot corpora are the strict guards.
            """,
            "",
            "## States",
            ""
        ]
        lines += screenshots.map { "- [\($0.state)](screenshots/\($0.fileName))" }
        lines.append("")
        for screenshot in screenshots {
            lines += ["### \(screenshot.state)", "", "![\(screenshot.state)](screenshots/\(screenshot.fileName))", ""]
        }
        return lines.joined(separator: "\n")
    }

    public init(capture: ShowcaseCapture,
                device: String,
                pose: String?,
                appearance: ShowcaseAppearance?,
                native: Bool,
                screenshots: [ShowcaseScreenshot],
                modulesDirectory: String = ModulesLocation.directory,
                appModule: String = AppIdentity.moduleName) {
        self.capture = capture
        self.device = device
        self.pose = pose
        self.appearance = appearance
        self.native = native
        self.screenshots = screenshots
        self.modulesDirectory = modulesDirectory
        self.appModule = appModule
    }
}
