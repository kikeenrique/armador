//
//  AppPlatforms.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The platforms the app ships on, read from `APP_PLATFORMS` in the app's `mise.toml` `[env]`.
///
/// ``Platform`` is every platform armador knows; an app need not ship on all of them. The test matrix
/// baseline, the simulator pins `mise.toml` must carry, the runtimes `armador machine` requires and the
/// default of `--platforms` follow this list. Unset or blank means every platform armador knows, so an
/// app that sets nothing keeps the full set.
public enum AppPlatforms {
    /// The variable that lists the platforms.
    public static let variable = "APP_PLATFORMS"

    /// The app's platforms in this process, or the error `APP_PLATFORMS` raises; read once.
    public static let current = Result { () throws(AppPlatformsError) in
        try platforms(environment: ProcessInfo.processInfo.environment)
    }

    /// The app's platforms in this process, every known platform when `APP_PLATFORMS` cannot be read.
    /// Only a default for APIs whose command has already checked ``current`` (``resolved()``).
    public static var declared: [Platform] {
        (try? current.get()) ?? Platform.allCases
    }

    /// The app's platforms in this process; throws when `APP_PLATFORMS` names an unknown platform or none.
    public static func resolved() throws(AppPlatformsError) -> [Platform] {
        try current.get()
    }

    /// The app's platforms `environment`'s `APP_PLATFORMS` lists.
    public static func platforms(environment: [String: String]) throws(AppPlatformsError) -> [Platform] {
        try parse(environment[variable])
    }

    /// The platforms `value` lists, separated by spaces or commas, in ``Platform`` order whatever order
    /// `value` gives, each once. Unset or blank means every platform armador knows. An unknown name, or
    /// separators with no name between them, throw rather than guess what the app ships on.
    public static func parse(_ value: String?) throws(AppPlatformsError) -> [Platform] {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return Platform.allCases
        }
        let names = value.split { $0.isWhitespace || $0 == "," }.map(String.init)
        guard !names.isEmpty else {
            throw .empty
        }
        let unknown = names.filter { Platform(rawValue: $0) == nil }
        guard unknown.isEmpty else {
            throw .unknown(unknown)
        }
        let listed = Set(names.compactMap(Platform.init(rawValue:)))
        return Platform.allCases.filter(listed.contains)
    }

    /// The error `environment`'s `APP_PLATFORMS` raises, or nil when it parses; `armador machine` reports
    /// it before any build starts.
    public static func problem(environment: [String: String]) -> AppPlatformsError? {
        do {
            _ = try platforms(environment: environment)
            return nil
        } catch {
            return error
        }
    }

    /// The platforms among `platforms` that run on a simulator, so need a simulator runtime and device
    /// type: iOS and visionOS. macOS tests run on the host Mac.
    public static func simulatorPlatforms(_ platforms: [Platform] = declared) -> [Platform] {
        platforms.filter { $0 != .macOS }
    }

    /// `requested` when every platform in it is one of `declared`; otherwise throws
    /// ``AppPlatformsError/undeclared(_:declared:)`` naming the others.
    public static func require(_ requested: [Platform],
                               declared: [Platform] = declared) throws(AppPlatformsError) -> [Platform] {
        let outside = requested.filter { !declared.contains($0) }
        guard outside.isEmpty else {
            throw .undeclared(outside, declared: declared)
        }
        return requested
    }

    /// The `--platforms` list of `release-all` / `upload-all`: `raw` parsed as ``Platform/parse(list:)``
    /// does and refused when it names a platform outside `declared`; `declared` itself when `raw` is nil.
    public static func requested(_ raw: String?, declared: [Platform] = declared) throws -> [Platform] {
        guard let raw else {
            return declared
        }
        return try require(Platform.parse(list: raw), declared: declared)
    }
}
