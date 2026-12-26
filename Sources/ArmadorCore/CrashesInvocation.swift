//
//  CrashesInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The `manzanero crashes` run behind `armador crashes` (`reference/commands.md`): armador supplies what it
/// alone knows, the bundle identifiers of a scheme's app and extensions and the checkout's simulator, and
/// manzanero reads and groups the crash reports.
///
/// The window, the frame limit, the symbols and the verdict pass through as typed: manzanero validates
/// them and owns their defaults, so armador never disagrees with the tool it runs.
public struct CrashesInvocation: Sendable, Equatable {
    /// Whose processes manzanero reads: the Mac's own (an app's Mac build) or one simulator's.
    public enum Target: Sendable, Equatable {
        case mac
        case simulator(udid: String)
    }

    /// The first manzanero with `crashes`.
    public static let lowestManzanero = "0.5.0"

    public let target: Target
    /// The scheme's app and extension bundle identifiers, app first.
    public let bundleIdentifiers: [String]
    /// `--since`, verbatim; nil leaves manzanero's default.
    public let since: String?
    /// `--limit`, verbatim; nil leaves manzanero's default.
    public let limit: String?
    /// `--symbols`, verbatim.
    public let symbols: String?
    /// `--fail-on-crash`: manzanero exits 2 when a crash of a named process is in the window.
    public let failOnCrash: Bool

    /// The arguments after `manzanero`, in the order of manzanero's synopsis.
    public var arguments: [String] {
        var arguments = ["crashes"]
        switch target {
        case .mac:
            arguments.append("--mac")
        case let .simulator(udid):
            arguments += ["--simulator", udid]
        }
        for identifier in bundleIdentifiers {
            arguments += ["--bundle", identifier]
        }
        if let since {
            arguments += ["--since", since]
        }
        if let limit {
            arguments += ["--limit", limit]
        }
        if let symbols {
            arguments += ["--symbols", symbols]
        }
        if failOnCrash {
            arguments.append("--fail-on-crash")
        }
        return arguments
    }

    public init(target: Target,
                bundleIdentifiers: [String],
                since: String? = nil,
                limit: String? = nil,
                symbols: String? = nil,
                failOnCrash: Bool = false) {
        self.target = target
        self.bundleIdentifiers = bundleIdentifiers
        self.since = since
        self.limit = limit
        self.symbols = symbols
        self.failOnCrash = failOnCrash
    }

    /// The target for `platform`: the Mac for macOS, else the simulator `simulatorUDID` names; nil when a
    /// simulator platform has no device to name.
    public static func target(platform: Platform, simulatorUDID: String?) -> Target? {
        switch platform {
        case .macOS:
            .mac
        case .iOS,
             .visionOS:
            simulatorUDID.map { .simulator(udid: $0) }
        case .watchOS,
             .tvOS:
            // `crashes` refuses watchOS and tvOS before it resolves a target.
            nil
        }
    }

    /// The bundle identifiers to read the crashes of: what `scheme` installs on `platform`, app first. The
    /// platform is not optional, because a scheme may build one app per platform, and another platform's
    /// app is not the one whose crashes were asked for.
    public static func bundleIdentifiers(ofScheme scheme: String,
                                         platform: Platform,
                                         facts: GatheredFacts) -> [String] {
        facts.installedBundleIdentifiers(ofScheme: scheme, platform: platform)
    }

    /// The version `manzanero --version` printed (`manzanero 0.5.0`): the last word that starts with a
    /// digit; nil when none does.
    public static func manzaneroVersion(fromOutput output: String) -> String? {
        output.split { $0.isWhitespace }
            .last { $0.first?.isNumber == true }
            .map(String.init)
    }

    /// The one line the command stops with when manzanero is missing (`found` nil) or older than
    /// ``lowestManzanero``; nil when it has `crashes`.
    public static func manzaneroStopLine(found: String?) -> String? {
        if let found, TuistVersionFloor.isSupported(found, lowest: lowestManzanero) {
            return nil
        }
        let shown = found.map { "manzanero \($0) is installed" } ?? "manzanero is not installed"
        return "✗ crashes runs `manzanero crashes`, which needs manzanero \(lowestManzanero) or later; "
            + "\(shown). Pin it in the app's mise.toml [tools] and run mise install."
    }
}
