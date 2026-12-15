//
//  PlatformCondition.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The platforms a Swift `#if` / `#elseif` condition admits, for `armador test-matrix`. Only what
//  the test sources use is understood: `os(…)`, `canImport(UIKit)` (iOS, visionOS and watchOS),
//  `canImport(AppKit)` (macOS), `canImport(WatchKit)` (watchOS), `DEBUG` (every test lane builds
//  Debug, so it admits every platform), `true` / `false`, and `!`, `&&`, `||` with parentheses
//  (``PlatformConditionParser``). Anything else is an error rather than a guess, so a new kind of
//  condition fails the measurement instead of miscounting it.
//

import ReleaseCore

/// The set of platforms a compilation condition admits.
public struct PlatformCondition: Equatable, Sendable {
    /// Every platform armador knows: what `DEBUG`, `true` and a negation start from. The scanner
    /// narrows each condition to the app's platforms (the default scheme's), so `os(visionOS)` in an app
    /// without visionOS admits nothing.
    public static let all = Set(Platform.allCases)

    /// The platforms on which the condition is true.
    public let platforms: Set<Platform>

    /// Evaluate `text`, the condition after `#if` / `#elseif` (a trailing `//` comment is ignored).
    public init(parsing text: String) throws(PlatformConditionError) {
        var parser = PlatformConditionParser(text: text)
        platforms = try parser.parse()
    }

    /// A bare identifier: `DEBUG` (every lane builds Debug), `true`, `false`.
    static func flag(_ name: String, in text: String) throws(PlatformConditionError) -> Set<Platform> {
        switch name {
        case "DEBUG",
             "true":
            all
        case "false":
            []
        default:
            throw .unknown(name, condition: text)
        }
    }

    /// A function-like condition: `os(…)` or `canImport(…)`.
    static func function(_ name: String, argument: String, in text: String) throws(PlatformConditionError)
        -> Set<Platform> {
        switch (name, argument) {
        case ("os", "iOS"):
            [.iOS]
        case ("os", "macOS"):
            [.macOS]
        case ("os", "visionOS"):
            [.visionOS]
        case ("os", "watchOS"):
            [.watchOS]
        case ("os", "tvOS"),
             ("os", "Linux"),
             ("os", "Windows"):
            []
        // Apple's framework pages: UIKit is available on iOS, visionOS and watchOS (and tvOS, which
        // armador does not build); AppKit on macOS; WatchKit on watchOS alone.
        case ("canImport", "UIKit"):
            [.iOS, .visionOS, .watchOS]
        case ("canImport", "AppKit"):
            [.macOS]
        case ("canImport", "WatchKit"):
            [.watchOS]
        default:
            throw .unknown("\(name)(\(argument))", condition: text)
        }
    }
}
