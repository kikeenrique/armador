//
//  TestInvocation+Tuist.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The argv of `armador test --xcodebuild via-tuist`: ``TestInvocation/xcodebuildArguments`` wrapped,
/// never duplicated. Tuist forwards them to xcodebuild verbatim and keeps a caller's
/// `-resultBundlePath`, so the bundle, the plan and the selectors stay armador's.
extension TestInvocation {
    /// Tuist's own options, placed before the passthrough arguments, which Tuist hands to xcodebuild
    /// from the first token it does not recognise on.
    ///
    /// - `--verbose`, every action: without it Tuist formats every xcodebuild line through xcbeautify,
    ///   and armador reads raw output. It also interleaves Tuist's debug lines (``PresignedURLRedaction``).
    /// - `--skip-quarantine`, on the actions that run tests: otherwise Tuist skips the tests its server
    ///   quarantines, which can turn a red run green, and armador owns the verdict. `build-for-testing`
    ///   would forward the flag to xcodebuild.
    ///
    /// Why each: `specs/build-and-commands.md` § *On `armador test`*.
    public var tuistOptions: [String] {
        switch mode {
        case .buildAndTest,
             .testWithoutBuilding:
            ["--verbose", "--skip-quarantine"]
        case .buildForTesting:
            ["--verbose"]
        }
    }

    /// Arguments for `tuist`: `xcodebuild <action>`, ``tuistOptions``, then the rest of
    /// ``xcodebuildArguments`` unchanged.
    public var tuistArguments: [String] {
        let xcodebuild = xcodebuildArguments
        return ["xcodebuild"] + xcodebuild.prefix(1) + tuistOptions + xcodebuild.dropFirst()
    }
}
