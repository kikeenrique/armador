//
//  ShowcaseStatusBar.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The status bar `armador showcase` gives an iOS simulator for the run: a fixed day and time, a full
/// battery and full signal. Which canvases get it is ``ShowcaseDisplay/overridesStatusBar``.
public enum ShowcaseStatusBar {
    /// Tuesday 9 January 2007, 09:41 on the device's own clock: Apple's conventional marketing date. The
    /// iPad's status bar shows the day beside the clock, so a bare time would leave two runs differing by
    /// the day they were taken.
    public static let wallClock = DateComponents(year: 2007, month: 1, day: 9, hour: 9, minute: 41)

    /// ``wallClock`` as the ISO 8601 string `simctl status_bar --time` takes, carrying `timeZone`'s offset.
    ///
    /// simctl converts the instant to the Mac's local time, so only that zone's offset reads 09:41. It
    /// refuses a string without a zone or without fractional seconds.
    public static func dateTime(timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let instant = calendar.date(from: wallClock) else {
            preconditionFailure("the fixed day and time exist in every time zone")
        }
        return instant.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon,
                                                         includingFractionalSeconds: true,
                                                         timeZone: timeZone))
    }

    /// The arguments of each `simctl status_bar` call that sets it on `udid`, in the order to run them. The
    /// caller spells `simctl status_bar` itself, so armador's launch scan reads the program at the call site.
    ///
    /// The date-time is a call of its own, and the last one: a battery or signal override in the same call
    /// or a later one makes the iPad show the wrong weekday for the day.
    public static func overrideCalls(udid: String, timeZone: TimeZone = .current) -> [[String]] {
        [
            [
                udid,
                "override",
                "--batteryState",
                "charged",
                "--batteryLevel",
                "100",
                "--cellularBars",
                "4",
                "--wifiBars",
                "3"
            ],
            [udid, "override", "--time", dateTime(timeZone: timeZone)]
        ]
    }
}
