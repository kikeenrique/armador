//
//  ReleaseVersion+Resolve.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Resolves a `ReleaseVersion` at a given instant — the one place that reads the clock (via `Date()`),
//  keeping `VersionComputer` itself clock-free and unit-testable. Shared by every subcommand that needs
//  the tag's version (archive, retain).
//

import Foundation
import ReleaseCore

extension ReleaseVersion {
    /// Resolve the release version now. `micro` overrides the marketing counter (default 100);
    /// `buildOverride` pins an explicit build number (e.g. to reuse one tag's value across all three
    /// platform archives).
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
