//
//  ShowcaseDisplay.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The display a showcase canvas photographs, whatever its orientation: a device model's screen (for
/// the iPhone Duo, one of its two displays, chosen by the hinge) or the host Mac's window.
///
/// Its raw values are the canvas names before orientation joined them, so each one is also the
/// deprecated alias of its ``defaultOrientation``'s canvas (``ShowcaseCanvas/deprecatedAlias(_:)``).
public enum ShowcaseDisplay: String, CaseIterable, Sendable {
    case iPhone = "iphone"
    case duoCover = "duo-cover"
    case duoInner = "duo-inner"
    case iPad = "ipad"
    case macOS = "macos"

    /// The platform the Showcase flow runs on for this display.
    public var platform: Platform {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner,
             .iPad:
            .iOS
        case .macOS:
            .macOS
        }
    }

    /// The mise `[env]` variable naming this display's device model; nil for the host Mac.
    ///
    /// The iPhone is the canonical device, so it reads the same variable every other iOS task does and
    /// needs no override.
    public var deviceTypeVariable: String? {
        switch self {
        case .iPhone:
            "SIM_DEVICE_TYPE_IOS"
        case .duoCover,
             .duoInner:
            "SIM_DEVICE_TYPE_DUO"
        case .iPad:
            "SIM_DEVICE_TYPE_IPAD"
        case .macOS:
            nil
        }
    }

    /// The iPhone Duo display the UI tests make active with `XCUIDevice.hinge` — `cover` or `inner`, the
    /// value of ``TestProcessVariables/duoDisplayVariable`` — or nil for a device without a hinge.
    /// armador only names it; the tests set the hinge themselves.
    public var duoDisplay: String? {
        switch self {
        case .duoCover:
            "cover"
        case .duoInner:
            "inner"
        case .iPhone,
             .iPad,
             .macOS:
            nil
        }
    }

    /// The `armador test --device` that lands on this display; nil for the host Mac, which is a platform
    /// rather than a device.
    public var testDevice: TestDevice? {
        switch self {
        case .iPhone:
            .iPhone
        case .duoCover:
            .duoCover
        case .duoInner:
            .duoInner
        case .iPad:
            .iPad
        case .macOS:
            nil
        }
    }

    /// The device's screen scale, which the committed @1x pictures divide the native pixels by; nil for
    /// the Mac, whose window scale is the host display's and is read at run time.
    public var screenScale: Int? {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner:
            3
        case .iPad:
            2
        case .macOS:
            nil
        }
    }

    /// The display's size in points as mise.toml's default model reports it, in the display's native
    /// orientation; nil for the Mac, whose window size is the host's. Another model in
    /// `SIM_DEVICE_TYPE_*` has another size, so a run compares the shape strictly and the size only
    /// as a warning.
    public var pointSize: ShowcasePictureSize? {
        switch self {
        case .iPhone:
            ShowcasePictureSize(width: 402, height: 874)
        case .duoCover:
            ShowcasePictureSize(width: 466, height: 678)
        case .duoInner:
            ShowcasePictureSize(width: 951, height: 669)
        case .iPad:
            ShowcasePictureSize(width: 1032, height: 1376)
        case .macOS:
            nil
        }
    }

    /// The orientation the display shows without being turned — what its deprecated alias runs; nil
    /// for the Mac, which has no device orientation.
    public var defaultOrientation: ShowcaseOrientation? {
        switch self {
        case .iPhone,
             .duoCover,
             .iPad:
            .portrait
        case .duoInner:
            .landscape
        case .macOS:
            nil
        }
    }

    /// The platform folder under `documentation/design/current/` the capture run is written to, as
    /// that folder's README lays it out.
    public var platformFolder: String {
        platform == .macOS ? "macos" : "ios"
    }

    /// The platform as the Capture Index's first column spells it.
    public var platformTitle: String {
        platform == .macOS ? "macOS" : "iOS"
    }

    /// A reader's name for the display, the first half of a canvas's title.
    public var title: String {
        switch self {
        case .iPhone:
            "iPhone"
        case .duoCover:
            "iPhone Duo, cover display"
        case .duoInner:
            "iPhone Duo, inner display"
        case .iPad:
            "iPad"
        case .macOS:
            "Mac"
        }
    }
}
