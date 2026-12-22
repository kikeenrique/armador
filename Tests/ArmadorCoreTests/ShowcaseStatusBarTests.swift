//
//  ShowcaseStatusBarTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The status bar `armador showcase` pins on a simulator: its fixed day and time as simctl accepts them,
/// the order of the `simctl` calls, and what the run's README says of it.
@Suite("Showcase — status bar")
struct ShowcaseStatusBarTests {
    @Test("the status bar's date-time is 09:41 on 9 January 2007 in the given zone, spelled as simctl accepts it",
          arguments: [
              ("Europe/Madrid", "2007-01-09T09:41:00.000+01:00"),
              ("America/New_York", "2007-01-09T09:41:00.000-05:00"),
              ("Asia/Kolkata", "2007-01-09T09:41:00.000+05:30"),
              ("UTC", "2007-01-09T09:41:00.000Z")
          ])
    func statusBarDateTime(zone: String, expected: String) throws {
        // Given: the zone of the Mac a run is taken on.
        let timeZone = try #require(TimeZone(identifier: zone))

        // When: the value of `--time` is built for it.
        let dateTime = ShowcaseStatusBar.dateTime(timeZone: timeZone)

        // Then: day and clock never move; only the offset does, with the fractional seconds simctl needs.
        #expect(dateTime == expected)
    }

    @Test("the status bar's fixed day is a Tuesday")
    func statusBarWeekday() throws {
        // Given: the fixed day and time in a Gregorian calendar.
        let calendar = Calendar(identifier: .gregorian)
        let date = try #require(calendar.date(from: ShowcaseStatusBar.wallClock))

        // When: its weekday is read.
        let weekday = calendar.component(.weekday, from: date)

        // Then: it is the one the iPad's status bar must show (Sunday is 1).
        #expect(weekday == 3)
    }

    @Test("the status bar override sets a full battery and full signal, then the fixed date-time alone and last")
    func statusBarOverride() throws {
        // Given: a Mac in Madrid's zone.
        let madrid = try #require(TimeZone(identifier: "Europe/Madrid"))

        // When: the `simctl status_bar` calls are built.
        let calls = ShowcaseStatusBar.overrideCalls(udid: "<udid>", timeZone: madrid)

        // Then: both calls in simctl's spelling; the iPad keeps the weekday only when the date-time is last.
        #expect(calls == [
            [
                "<udid>", "override",
                "--batteryState", "charged",
                "--batteryLevel", "100",
                "--cellularBars", "4",
                "--wifiBars", "3"
            ],
            ["<udid>", "override", "--time", "2007-01-09T09:41:00.000+01:00"]
        ])
    }

    @Test("the README states the fixed day and time on a simulator canvas, beside the run's real day, and none on the Mac")
    func readmeStatesTheStatusBar() {
        // Given: an iPad run and a Mac run of the same day.
        let iPad = ShowcaseReadme(capture: ShowcaseCapture(canvas: .iPadLandscape, date: "2026-11-02"),
                                  device: "iPad Pro 13-inch (M5), iOS 27.2",
                                  pose: nil,
                                  appearance: .light,
                                  native: false,
                                  screenshots: [])
        let mac = ShowcaseReadme(capture: ShowcaseCapture(canvas: .macOS, date: "2026-11-02"),
                                 device: "this Mac",
                                 pose: nil,
                                 appearance: nil,
                                 native: false,
                                 screenshots: [])

        // When: their texts are written.
        let iPadText = iPad.text
        let macText = mac.text

        // Then: the pictures' day is explained, the title keeps the capture's, and the Mac's bar is its own.
        #expect(iPadText.contains("""
        - **Status bar:** overridden to 09:41 on Tuesday 9 January 2007, full battery, full signal
        """))
        #expect(iPadText.hasPrefix("# Showcase: iPad, landscape, 2026-11-02"))
        #expect(!macText.contains("Status bar"))
    }
}
