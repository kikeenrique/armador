//
//  AppPlatforms.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The platforms a scheme builds for, read from the gathered facts (``AppContext/schemePlatforms``): the
/// destinations of the targets the scheme builds.
///
/// ``Platform`` is every platform armador knows; a scheme need not build for all of them. "The app's
/// platforms" are those of the scheme a command works on, the default scheme when none is named: the test
/// matrix baseline, the simulator pins `mise.toml` must carry, the runtimes `armador machine` requires and
/// the default of `--platforms` follow them.
public enum AppPlatforms {
    /// The default scheme's platforms in this process.
    public static var declared: [Platform] {
        AppContextStore.current.platforms
    }

    /// The default scheme's platforms plus the tests scheme's in this process
    /// (``AppContext/testedPlatforms``): what the runtime and simulator-pin checks follow.
    public static var tested: [Platform] {
        AppContextStore.current.testedPlatforms
    }

    /// The default scheme's platforms in this process.
    public static func resolved() -> [Platform] {
        declared
    }

    /// The platforms of `scheme` in `context`; throws for a scheme the facts do not know.
    public static func platforms(ofScheme scheme: String,
                                 in context: AppContext = AppContextStore.current) throws(AppPlatformsError)
        -> [Platform] {
        guard let platforms = context.platforms(ofScheme: scheme) else {
            throw .unknownScheme(scheme)
        }
        return platforms
    }

    /// The platforms among `platforms` that run on a simulator, so need a simulator runtime and device
    /// type: iOS, visionOS, watchOS and tvOS. macOS tests run on the host Mac.
    public static func simulatorPlatforms(_ platforms: [Platform] = declared) -> [Platform] {
        platforms.filter { $0 != .macOS }
    }

    /// `requested` when every platform in it is one of `declared`, the platforms of `scheme`; otherwise
    /// throws ``AppPlatformsError/undeclared(_:scheme:declared:)`` naming the others.
    public static func require(_ requested: [Platform],
                               scheme: String = AppContextStore.current.name,
                               declared: [Platform] = declared) throws(AppPlatformsError) -> [Platform] {
        let outside = requested.filter { !declared.contains($0) }
        guard outside.isEmpty else {
            throw .undeclared(outside, scheme: scheme, declared: declared)
        }
        return requested
    }

    /// `requested` when every platform in it is one of `tested`, the platforms of `app`'s default scheme
    /// and its tests scheme; otherwise throws ``AppPlatformsError/untested(_:app:tested:)`` naming the
    /// others. For the simulator commands, which take no scheme to pass instead.
    public static func requireTested(_ requested: [Platform],
                                     app: String = AppContextStore.current.name,
                                     tested: [Platform] = tested) throws(AppPlatformsError) -> [Platform] {
        let outside = requested.filter { !tested.contains($0) }
        guard outside.isEmpty else {
            throw .untested(outside, app: app, tested: tested)
        }
        return requested
    }

    /// The `--platforms` list of `release-all` / `upload-all`: `raw` parsed as ``Platform/parse(list:)``
    /// does and refused when it names a platform outside `declared`; the releasable platforms of
    /// `declared` when `raw` is nil, so a scheme that also builds for watchOS releases without it, and one
    /// that builds for tvOS releases it too.
    public static func requested(_ raw: String?,
                                 scheme: String = AppContextStore.current.name,
                                 declared: [Platform] = declared) throws -> [Platform] {
        guard let raw else {
            return declared.filter(\.isReleasable)
        }
        return try require(Platform.parse(list: raw), scheme: scheme, declared: declared)
    }
}
