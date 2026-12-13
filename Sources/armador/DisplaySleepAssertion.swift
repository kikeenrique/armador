//
//  DisplaySleepAssertion.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A power assertion that keeps the display from idling to sleep while a macOS UI-test run drives the
//  desktop, so an unattended run does not reach the display-sleep idle timer and the screen lock that
//  follows it. Darwin-only; on Linux it takes nothing
//  (specs/build-and-commands.md § Tests, *The macOS UI preflight*).
//

import Foundation
#if os(macOS)
    import IOKit.pwr_mgt
#endif

final class DisplaySleepAssertion {
    /// The name `pmset -g assertions` lists the assertion under.
    static let name = "armador test — a macOS UI-test run drives the desktop"

    #if os(macOS)
        private let identifier: IOPMAssertionID
    #endif
    private var released = false

    /// The assertion's id, for the banner line.
    var summary: String {
        #if os(macOS)
            "id \(identifier)"
        #else
            "none"
        #endif
    }

    #if os(macOS)
        private init(identifier: IOPMAssertionID) {
            self.identifier = identifier
        }
    #endif

    /// Takes a `PreventUserIdleDisplaySleep` assertion, or returns `nil` when power management refuses
    /// it or the platform has none.
    static func take() -> DisplaySleepAssertion? {
        #if os(macOS)
            var identifier = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                                     IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                     name as CFString,
                                                     &identifier)
            guard result == kIOReturnSuccess else {
                return nil
            }
            return DisplaySleepAssertion(identifier: identifier)
        #else
            return nil
        #endif
    }

    /// Releases the assertion; a second call does nothing.
    func release() {
        guard !released else {
            return
        }
        released = true
        #if os(macOS)
            IOPMAssertionRelease(identifier)
        #endif
    }

    deinit {
        release()
    }
}
