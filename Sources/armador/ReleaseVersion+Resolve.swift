//
//  ReleaseVersion+Resolve.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The one place a release version reads the clock, so `VersionComputer` stays clock-free and
//  unit-testable.
//

import Foundation
import ReleaseCore

extension ReleaseVersion {
    /// The release version now. `micro` sets the marketing counter; `buildOverride` pins an explicit
    /// build number, to share one tag's value across every platform's archive.
    static func resolve(micro: Int = ReleaseConfig.defaultMicro, buildOverride: String? = nil) -> ReleaseVersion {
        let now = Date()
        let (year, month) = yearAndMonth(of: now)
        let marketing = VersionComputer.marketing(year: year, month: month, micro: micro)
        let build = buildOverride ?? VersionComputer.buildNumber(from: now)
        return ReleaseVersion(marketing: marketing, build: build)
    }

    /// The version a repository tagged `v<version>` releases now, given its tags and the version its
    /// sources declare (`VersionComputer.nextMarketing`).
    static func next(tags: [String], tagsAtHead: [String], declared: String?) -> String {
        let (year, month) = yearAndMonth(of: Date())
        return VersionComputer.nextMarketing(year: year,
                                             month: month,
                                             tags: tags,
                                             tagsAtHead: tagsAtHead,
                                             declared: declared)
    }

    /// The year and month of `date` in UTC, the build number's clock.
    private static func yearAndMonth(of date: Date) -> (year: Int, month: Int) {
        let components = VersionComputer.utcCalendar.dateComponents([.year, .month], from: date)
        return (components.year ?? 0, components.month ?? 0)
    }
}
