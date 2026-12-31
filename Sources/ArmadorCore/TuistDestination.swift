//
//  TuistDestination.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Tuist's destination names and the armador `Platform` each one builds for.
public enum TuistDestination {
    /// The destinations armador builds for, in `Platform` order, the iPhone before the iPad.
    private static let known = ["iPhone", "iPad", "mac", "appleVision", "appleWatch", "appleTv"]

    /// The platform `destination` builds for; nil for a destination armador does not build yet (Mac
    /// Catalyst, the iPad-design variants), which the gathered facts keep by name.
    public static func platform(of destination: String) -> Platform? {
        switch destination {
        case "iPhone",
             "iPad":
            .iOS
        case "mac":
            .macOS
        case "appleVision":
            .visionOS
        case "appleWatch":
            .watchOS
        case "appleTv":
            .tvOS
        default:
            nil
        }
    }

    /// The platforms `destinations` build for, in `Platform` order, each once.
    public static func platforms(of destinations: [String]) -> [Platform] {
        let found = Set(destinations.compactMap(platform(of:)))
        return Platform.allCases.filter(found.contains)
    }

    /// `destinations` in one fixed order, each once: those armador builds for in `Platform` order, the
    /// iPhone before the iPad, then the others sorted.
    public static func ordered(_ destinations: [String]) -> [String] {
        known.filter(destinations.contains) + unsupported(destinations)
    }

    /// The destinations among `destinations` armador does not build for, sorted, each once.
    public static func unsupported(_ destinations: [String]) -> [String] {
        Array(Set(destinations.filter { platform(of: $0) == nil })).sorted()
    }
}
