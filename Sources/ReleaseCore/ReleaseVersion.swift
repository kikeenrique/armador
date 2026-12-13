//
//  ReleaseVersion.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Versioning strategy (ADR-0002 facet c): CalVer marketing + single-integer date-time build.
//
//    CFBundleShortVersionString = YYYY.MM.MICRO   e.g. 2026.07.100  (zero-padded month, MICRO ≥ 100)
//    CFBundleVersion            = YYMMDDHHMM       e.g. 2607161430   (UTC, bare integer — no dot)
//
//  The build number is a bare integer so Xcode Cloud accepts it, is strictly monotonic (satisfies the
//  macOS "always increment across versions" rule), is stateless (no shared counter), and — with a
//  2-digit year — fits under the ~uint32 App Store Connect field ceiling (a 12-digit YYYYMMDDHHMM would
//  overflow it). Computed in UTC so a machine in another timezone can't stamp a colliding value.
//

import Foundation

public struct ReleaseVersion: Equatable, Sendable {
    /// `CFBundleShortVersionString` — store-visible marketing version.
    public let marketing: String
    /// `CFBundleVersion` — build number.
    public let build: String

    /// The git/GitHub-Release tag for this build — marketing **and** build number, so every build maps
    /// to a unique tag (the ADR allows multiple builds under one marketing version, which a marketing-only
    /// tag would collide on). Uses `_` to separate the two (a valid git ref character), e.g.
    /// `v2026.07.100_2607181747`.
    public var tag: String {
        "v\(marketing)_\(build)"
    }

    /// The `YYYY-MM-DD` folder Xcode Organizer groups archives under, derived from the `YYMMDD…` build
    /// number (not the wall clock) so every phase computes the same folder from the recorded version.
    /// Falls back to a stable folder named after the app if the build isn't the canonical 10-digit
    /// date-time integer (e.g. a hand-passed `--build` override).
    public var organizerDateFolder: String {
        let digits = build.prefix(6)
        guard digits.count == 6, digits.allSatisfy(\.isNumber) else {
            return AppIdentity.name
        }
        let yy = digits.prefix(2)
        let mm = digits.dropFirst(2).prefix(2)
        let dd = digits.dropFirst(4).prefix(2)
        return "20\(yy)-\(mm)-\(dd)"
    }

    public init(marketing: String, build: String) {
        self.marketing = marketing
        self.build = build
    }

    /// The version a release tag names (`v2026.11.100_2611071307`): the tag comes first and the build
    /// takes its version from it. nil for any other shape.
    public init?(tag: String) {
        guard tag.hasPrefix("v") else {
            return nil
        }
        let parts = tag.dropFirst().split(separator: "_", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty, parts[1].allSatisfy(\.isNumber) else {
            return nil
        }
        self.init(marketing: String(parts[0]), build: String(parts[1]))
    }
}
