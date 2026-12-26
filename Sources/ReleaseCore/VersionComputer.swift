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
    /// The counter of a month's first release.
    public static let firstMicro = 100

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

    /// The version to release in `year` and `month`, in a repository whose releases are tagged
    /// `v<version>`: one past the highest counter among the month's `tags`, else ``firstMicro``. A tag of
    /// any other shape (another month, a suffix, a build number) does not count.
    ///
    /// `declared`, the version the sources state, is the answer itself while its release is unfinished,
    /// so a rerun does not move: it is of this month, and no tag of it exists or its tag is one of
    /// `tagsAtHead`.
    public static func nextMarketing(year: Int,
                                     month: Int,
                                     tags: [String],
                                     tagsAtHead: [String],
                                     declared: String?) -> String {
        if let declared, micro(ofTag: "v\(declared)", year: year, month: month) != nil,
           !tags.contains("v\(declared)") || tagsAtHead.contains("v\(declared)") {
            return declared
        }
        let highest = tags.compactMap { micro(ofTag: $0, year: year, month: month) }.max()
        return marketing(year: year, month: month, micro: highest.map { $0 + 1 } ?? firstMicro)
    }

    /// The counter of `tag` when it is exactly `v<YYYY>.<MM>.<N>` for that year and month, else nil.
    private static func micro(ofTag tag: String, year: Int, month: Int) -> Int? {
        // Written again and compared whole, so a sign, a leading zero or an unpadded month is refused.
        guard let micro = tag.split(separator: ".").last.flatMap({ Int($0) }),
              tag == "v\(marketing(year: year, month: month, micro: micro))"
        else {
            return nil
        }
        return micro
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
