//
//  XcodebuildRoute+Build.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The whole build launch — program, argv, xcsift flags and output boundary — of `armador build` and of
/// the build inside `armador run` / `armador shot`, composed in one place so the three cannot drift.
///
/// Both routes feed xcsift raw xcodebuild output with the same flags; via-tuist adds `--verbose`, which
/// keeps Tuist's formatter out of the stream, and bounds xcsift's input at xcodebuild's terminal marker
/// (``XcodebuildOutputBoundary``) because Tuist prints its own lines after it.
/// `specs/build-and-commands.md` § On `armador build`, `run` and `shot`.
extension XcodebuildRoute {
    /// What `armador build`, `armador run` and `armador shot` get when `--xcodebuild` is not typed:
    /// `via-tuist` (`tuist xcodebuild build --verbose`).
    public static let buildDefault: XcodebuildRoute = .viaTuist

    /// The launch that builds `invocation` through this route.
    public func buildLaunch(for invocation: BuildInvocation) -> BuildLaunch {
        switch self {
        case .viaTuist:
            BuildLaunch(program: program,
                        arguments: invocation.tuistArguments,
                        xcsiftArguments: BuildInvocation.xcsiftArguments,
                        boundsOutputAtMarker: true)
        case .direct:
            BuildLaunch(program: program,
                        arguments: invocation.xcodebuildArguments,
                        xcsiftArguments: BuildInvocation.xcsiftArguments,
                        boundsOutputAtMarker: false)
        }
    }
}
