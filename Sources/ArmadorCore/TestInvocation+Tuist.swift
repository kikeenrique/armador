//
//  TestInvocation+Tuist.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The argv of `armador test --xcodebuild via-tuist` (``XcodebuildRoute/viaTuist``):
//  `tuist xcodebuild <action>`, Tuist's own options, then the rest of
//  ``TestInvocation/xcodebuildArguments`` unchanged. That property stays the single source of every
//  xcodebuild flag; this only wraps it. Tuist 4.212.0 forwards its passthrough arguments to
//  `xcrun xcodebuild` verbatim and keeps a caller's `-resultBundlePath` (it adds its own only when none
//  is passed), so the result bundle, the plan and the selectors are armador's.
//

import Foundation

extension TestInvocation {
    /// Tuist's own options, placed BEFORE the passthrough xcodebuild arguments (its `xcodebuild`
    /// subcommands capture everything from the first unrecognised token on and hand it to xcodebuild).
    ///
    /// - `--verbose`, every action: without it Tuist runs every xcodebuild line through its xcbeautify
    ///   formatter (`XcodeBuildController.run` formats unless verbose), and armador's tee + xcsift
    ///   contract is RAW xcodebuild output (``xcsiftArguments`` carries no `--xcbeautify`, TC-82). With it
    ///   each xcodebuild line is printed verbatim — and Tuist's own debug lines, its HTTP requests among
    ///   them, are interleaved on the same stream (``PresignedURLRedaction``). Tuist strips `--verbose`
    ///   from its argv before parsing, so it is valid on every subcommand.
    /// - `--skip-quarantine`, `test` and `test-without-building` only: by default Tuist appends a
    ///   `-skip-testing` for each test the server lists as quarantined and turns a red run green when only
    ///   quarantined tests failed. armador owns the verdict and holds no test back
    ///   (`WrapperHasNoProjectKnowledgeTests`), so the server must not either. `build-for-testing` has no
    ///   such flag (it runs no test) — passed there it would be forwarded to xcodebuild as an argument.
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
