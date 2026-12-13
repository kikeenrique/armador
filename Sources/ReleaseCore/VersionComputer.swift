//
//  VersionComputer.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Pure computation + validation for the ADR-0002 versioning scheme (see ReleaseVersion). Kept free of
//  any clock read so it is trivially unit-testable against fixed instants.
//

import Foundation

public enum VersionComputer {
    /// A Gregorian calendar pinned to UTC — the single clock the build number is stamped from.
    public static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }

    /// The `CFBundleVersion` build number for a given instant: UTC `YYMMDDHHMM` as a bare integer string.
    public static func buildNumber(from date: Date, calendar: Calendar = utcCalendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let year = (parts.year ?? 0) % 100
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        let hour = parts.hour ?? 0
        let minute = parts.minute ?? 0
        return String(format: "%02d%02d%02d%02d%02d", year, month, day, hour, minute)
    }

    /// The `CFBundleShortVersionString` marketing version: `YYYY.MM.MICRO` (zero-padded month).
    /// `micro` is a human-set release counter starting at 100 — it disambiguates multiple releases in a
    /// month; it is never derived from the calendar day.
    public static func marketing(year: Int, month: Int, micro: Int) -> String {
        String(format: "%04d.%02d.%d", year, month, micro)
    }

    /// Apple's format rule for both version keys: 1–3 period-separated integers, digits only.
    public static func isValidVersionField(_ value: String) -> Bool {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (1 ... 3).contains(parts.count) else {
            return false
        }
        return parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
    }

    /// The build number must parse as an integer within the uint32 field ceiling ASC enforces.
    public static func fitsBuildCeiling(_ build: String) -> Bool {
        guard let value = UInt64(build) else {
            return false
        }
        return value <= UInt64(UInt32.max)
    }
}
