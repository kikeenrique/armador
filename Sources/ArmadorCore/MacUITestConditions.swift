//
//  MacUITestConditions.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What this Mac's console and displays look like before a macOS UI-test or snapshot run: the input of
/// ``MacUITestPreflight/verdict(for:startsRun:)`` and ``MacSnapshotPreflight/verdict(for:)``, read by
/// armador's macOS-only reader.
///
/// An optional is a value the reader could not get, which the verdict treats as unknown rather than
/// as a failure (specs/build-and-commands.md § Tests, *The macOS UI preflight*).
public struct MacUITestConditions: Equatable, Sendable {
    /// The short name of the user armador runs as — the user whose session XCTest drives.
    public var userName: String

    /// The short name of the user logged in on the console (`SCDynamicStoreCopyConsoleUser`); `nil`
    /// when nobody is.
    public var consoleUserName: String?

    /// Whether armador runs inside a window-server session (`CGSessionCopyCurrentDictionary` returned
    /// a dictionary).
    public var hasGUISession: Bool

    /// The session's `kCGSessionOnConsoleKey`; `nil` without a session or without the key.
    public var sessionOnConsole: Bool?

    /// The session's screen-lock flag, an undocumented key; `nil` without a session or without the key.
    /// The session writes the key while the screen is locked and omits it while unlocked, so with a
    /// session `nil` reads as unlocked; only ``hasGUISession`` being `false` leaves the lock unknown.
    public var screenLocked: Bool?

    /// Displays with framebuffer hardware connected (`CGGetOnlineDisplayList`).
    public var onlineDisplays: Int

    /// Online displays that are not asleep (`CGDisplayIsAsleep`).
    public var awakeDisplays: Int

    /// The main display's scale, its mode's pixels over its points (``displayScale(points:pixels:)``);
    /// `nil` when the display or its mode could not be read. Only ``MacSnapshotPreflight`` judges it: a
    /// UI run compares no pixels.
    public var mainDisplayScale: Double?

    public init(userName: String,
                consoleUserName: String?,
                hasGUISession: Bool,
                sessionOnConsole: Bool?,
                screenLocked: Bool?,
                onlineDisplays: Int,
                awakeDisplays: Int,
                mainDisplayScale: Double?) {
        self.userName = userName
        self.consoleUserName = consoleUserName
        self.hasGUISession = hasGUISession
        self.sessionOnConsole = sessionOnConsole
        self.screenLocked = screenLocked
        self.onlineDisplays = onlineDisplays
        self.awakeDisplays = awakeDisplays
        self.mainDisplayScale = mainDisplayScale
    }

    /// The scale of a display mode `points` wide that draws `pixels` across; `nil` when either is not
    /// positive, which describes no mode.
    public static func displayScale(points: Int, pixels: Int) -> Double? {
        guard points > 0, pixels > 0 else {
            return nil
        }
        return Double(pixels) / Double(points)
    }
}
