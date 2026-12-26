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
/// The raw value of a display that turns is the canvas name from before orientation joined it, so it is
/// also the deprecated alias of its ``defaultOrientation``'s canvas
/// (``ShowcaseCanvas/deprecatedAlias(_:)``); the raw value of one that does not is its canvas's own name.
public enum ShowcaseDisplay: String, CaseIterable, Sendable {
    case iPhone = "iphone"
    case duoCover = "duo-cover"
    case duoInner = "duo-inner"
    case iPad = "ipad"
    case macOS = "macos"
    case tvOS = "tvos"
    case visionOS = "visionos"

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
        case .tvOS:
            .tvOS
        case .visionOS:
            .visionOS
        }
    }

    /// Whether the flow runs on a simulator, which armador boots, rather than on this Mac.
    public var runsOnSimulator: Bool {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner,
             .iPad,
             .tvOS,
             .visionOS:
            true
        case .macOS:
            false
        }
    }

    /// The mise `[env]` variable naming this display's device model; nil for the host Mac.
    ///
    /// The iPhone, Apple TV and Apple Vision Pro are their platforms' canonical devices, so each reads the
    /// variable every other command of its platform does and needs no override
    /// (``ShowcaseSimulatorEnvironment``).
    public var deviceTypeVariable: String? {
        switch self {
        case .iPhone,
             .tvOS,
             .visionOS,
             .macOS:
            SimulatorList.deviceTypeEnvironmentVariable(for: platform)
        case .duoCover,
             .duoInner:
            "SIM_DEVICE_TYPE_DUO"
        case .iPad:
            "SIM_DEVICE_TYPE_IPAD"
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
             .macOS,
             .tvOS,
             .visionOS:
            nil
        }
    }

    /// The `armador test --device` that lands on this display; nil for the Mac, Apple TV and Apple Vision
    /// Pro, each named by its platform rather than by a device.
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
        case .macOS,
             .tvOS,
             .visionOS:
            nil
        }
    }

    /// Whether the run sets the simulator's status bar (``ShowcaseStatusBar``).
    ///
    /// Only on iOS. Neither Apple's documentation nor `simctl help status_bar` says that the override works
    /// on a tvOS or visionOS simulator, so none is sent there.
    public var overridesStatusBar: Bool {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner,
             .iPad:
            true
        case .macOS,
             .tvOS,
             .visionOS:
            false
        }
    }

    /// Whether the run pins the simulator's appearance (``ShowcaseAppearance``).
    ///
    /// iOS and tvOS have a light and a dark appearance. visionOS has no Dark Mode (Human Interface
    /// Guidelines, Dark Mode, Platform considerations), so there is nothing to pin. Apple documents
    /// `simctl ui <device> appearance` for iOS simulators (Xcode 11.4 Release Notes); that a tvOS simulator
    /// takes it needs checking in a run.
    public var pinsAppearance: Bool {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner,
             .iPad,
             .tvOS:
            true
        case .macOS,
             .visionOS:
            false
        }
    }

    /// The device's screen scale, which the committed @1x pictures divide the native pixels by; nil for
    /// the Mac, whose window scale is the host display's and is read at run time, and for Apple TV and
    /// Apple Vision Pro, whose capture's scale is not known
    /// (``ShowcaseCanvas/keepsNativePictures``).
    public var screenScale: Int? {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner:
            3
        case .iPad:
            2
        case .macOS,
             .tvOS,
             .visionOS:
            nil
        }
    }

    /// The display's size in points as mise.toml's default model reports it, in the display's native
    /// orientation; nil for the Mac, whose window size is the host's, and for Apple TV and Apple Vision
    /// Pro, whose capture's size is not known. Another model in `SIM_DEVICE_TYPE_*` has another size, so a
    /// run compares the shape strictly and the size only as a warning.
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
        case .macOS,
             .tvOS,
             .visionOS:
            nil
        }
    }

    /// The orientation the display shows without being turned — what its deprecated alias runs; nil
    /// for a display with no device orientation.
    public var defaultOrientation: ShowcaseOrientation? {
        switch self {
        case .iPhone,
             .duoCover,
             .iPad:
            .portrait
        case .duoInner:
            .landscape
        case .macOS,
             .tvOS,
             .visionOS:
            nil
        }
    }

    /// The platform folder under `documentation/design/current/` the capture run is written to, as
    /// that folder's README lays it out.
    public var platformFolder: String {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner,
             .iPad:
            "ios"
        case .macOS:
            "macos"
        case .tvOS:
            "tvos"
        case .visionOS:
            "visionos"
        }
    }

    /// The platform as the Capture Index's first column spells it.
    public var platformTitle: String {
        switch self {
        case .iPhone,
             .duoCover,
             .duoInner,
             .iPad:
            "iOS"
        case .macOS:
            "macOS"
        case .tvOS:
            "tvOS"
        case .visionOS:
            "visionOS"
        }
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
        case .tvOS:
            "Apple TV"
        case .visionOS:
            "Apple Vision Pro"
        }
    }
}
