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
        let calendar = VersionComputer.utcCalendar
        let components = calendar.dateComponents([.year, .month], from: now)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let marketing = VersionComputer.marketing(year: year, month: month, micro: micro)
        let build = buildOverride ?? VersionComputer.buildNumber(from: now, calendar: calendar)
        return ReleaseVersion(marketing: marketing, build: build)
    }
}
