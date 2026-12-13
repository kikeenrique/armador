//
//  ShowcaseCanvas.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// One canvas `armador showcase` photographs the app on: a display (``ShowcaseDisplay`` — a device
/// model's screen, one of the iPhone Duo's two displays, or the host Mac's window) in one orientation.
///
/// The device MODEL of each simulator canvas is read from mise.toml `[env]` through
/// ``deviceTypeVariable``, never spelled here, so the canvas set and the simulator matrix have one
/// source (specs/build-and-commands.md § Run, screenshot, inspect).
public enum ShowcaseCanvas: String, CaseIterable, Sendable {
    case iPhonePortrait = "iphone-portrait"
    case iPhoneLandscape = "iphone-landscape"
    case iPadPortrait = "ipad-portrait"
    case iPadLandscape = "ipad-landscape"
    case duoCoverPortrait = "duo-cover-portrait"
    case duoCoverLandscape = "duo-cover-landscape"
    case duoInnerLandscape = "duo-inner-landscape"
    case duoInnerPortrait = "duo-inner-portrait"
    case macOS = "macos"

    /// The display this canvas photographs.
    public var display: ShowcaseDisplay {
        switch self {
        case .iPhonePortrait,
             .iPhoneLandscape:
            .iPhone
        case .iPadPortrait,
             .iPadLandscape:
            .iPad
        case .duoCoverPortrait,
             .duoCoverLandscape:
            .duoCover
        case .duoInnerLandscape,
             .duoInnerPortrait:
            .duoInner
        case .macOS:
            .macOS
        }
    }

    /// The shape the app's window is turned to before any state is photographed; nil for the Mac,
    /// whose window has no device orientation.
    public var orientation: ShowcaseOrientation? {
        switch self {
        case .iPhonePortrait,
             .iPadPortrait,
             .duoCoverPortrait,
             .duoInnerPortrait:
            .portrait
        case .iPhoneLandscape,
             .iPadLandscape,
             .duoCoverLandscape,
             .duoInnerLandscape:
            .landscape
        case .macOS:
            nil
        }
    }

    /// The `Showcase.xctestplan` configuration the run selects: the orientation's, or `Window` — no
    /// orientation argument — for the Mac.
    public var testPlanConfiguration: String {
        orientation?.testPlanConfiguration ?? "Window"
    }

    /// The 1x picture size for mise.toml's default model, turned to the canvas's orientation; nil for
    /// the Mac (``ShowcaseDisplay/pointSize``).
    public var pictureSize: ShowcasePictureSize? {
        guard let size = display.pointSize, let orientation else {
            return nil
        }
        return size.turned(to: orientation)
    }

    /// The platform the Showcase flow runs on for this canvas.
    public var platform: Platform {
        display.platform
    }

    /// The mise `[env]` variable naming this canvas's device model; nil for the host Mac.
    public var deviceTypeVariable: String? {
        display.deviceTypeVariable
    }

    /// The iPhone Duo display the flow makes active (``ShowcaseDisplay/duoDisplay``); nil for a device
    /// without a hinge.
    public var duoDisplay: String? {
        display.duoDisplay
    }

    /// The device's screen scale (``ShowcaseDisplay/screenScale``).
    public var screenScale: Int? {
        display.screenScale
    }

    /// The platform folder under `documentation/design/current/` the capture run is written to.
    public var platformFolder: String {
        display.platformFolder
    }

    /// The platform as the Capture Index's first column spells it.
    public var platformTitle: String {
        display.platformTitle
    }

    /// A reader's name for the canvas, for the README title and the index row: the display, then the
    /// orientation (`iPad, landscape`).
    public var title: String {
        guard let orientation else {
            return display.title
        }
        return "\(display.title), \(orientation.rawValue)"
    }

    /// The canvas a pre-orientation name runs — `iphone`, `duo-cover`, `duo-inner`, `ipad` — each the
    /// orientation that display showed before orientation was part of the canvas; nil for any other
    /// argument. `macos` is still a canvas, so it is no alias.
    public static func deprecatedAlias(_ argument: String) -> ShowcaseCanvas? {
        guard ShowcaseCanvas(rawValue: argument) == nil,
              let display = ShowcaseDisplay(rawValue: argument),
              let orientation = display.defaultOrientation else {
            return nil
        }
        return allCases.first { $0.display == display && $0.orientation == orientation }
    }

    /// The canvases one argument selects: one canvas by its name or its deprecated alias, or every
    /// canvas in declaration order for `all`. Empty for anything else.
    public static func selection(_ argument: String) -> [ShowcaseCanvas] {
        if argument == "all" {
            return allCases
        }
        return (ShowcaseCanvas(rawValue: argument) ?? deprecatedAlias(argument)).map { [$0] } ?? []
    }
}
