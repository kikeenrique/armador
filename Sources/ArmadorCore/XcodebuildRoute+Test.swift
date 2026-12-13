//
//  XcodebuildRoute+Test.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// `armador test --xcodebuild direct|via-tuist`: `via-tuist` wraps the same xcodebuild line and uploads
/// the result bundle for Tuist's test insights. ``TestInvocation/xcodebuildArguments`` stays the single
/// source of every xcodebuild flag, and the raw log, bundle, summary and verdict are armador's either way.
extension XcodebuildRoute {
    /// What an `armador test` run gets when `--xcodebuild` is not typed: `direct`.
    public static let testDefault: XcodebuildRoute = .direct

    /// `armador test`'s pre-run `▶ xcodebuild:` line, e.g. `via-tuist (tuist xcodebuild; …)`.
    public var testSummary: String {
        switch self {
        case .direct:
            "direct"
        case .viaTuist:
            "via-tuist (tuist xcodebuild; uploads the run for Tuist's test insights)"
        }
    }

    /// The program and argv this route launches for `invocation`: xcodebuild's own arguments, or those
    /// wrapped for `tuist xcodebuild`.
    public func command(for invocation: TestInvocation) -> (program: String, arguments: [String]) {
        switch self {
        case .direct:
            (program, invocation.xcodebuildArguments)
        case .viaTuist:
            (program, invocation.tuistArguments)
        }
    }
}
