//
//  XcresultTestSpanPass.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// `armador test`'s read of the lane's `.xcresult` for the timing line's test time; the parse is
/// `XcresultTestSpan`.
///
/// Best-effort and bounded: any failure is `nil`, which `TestLaneTiming` turns into the xcsift fallback
/// or `n/a`. It never throws, so it cannot change a lane's exit code; on Linux there is nothing to read.
enum XcresultTestSpanPass {
    /// How long the read may take; it bounds only a pathological case.
    static let timeoutSeconds: TimeInterval = 30

    /// The tests' span in seconds, or `nil` when the bundle gave none or the run's mode executes no test.
    static func read(bundle: URL, mode: TestBuildMode) async -> TimeInterval? {
        #if canImport(Darwin)
            let arguments = XcresultTestSpan.xcrunArguments(bundle: bundle, mode: mode)
            guard !arguments.isEmpty, FileManager.default.fileExists(atPath: bundle.path) else {
                return nil
            }
            guard let json = try? await Shell.run("xcrun",
                                                  arguments,
                                                  echo: false,
                                                  stream: false,
                                                  mergeStandardError: false,
                                                  timeout: timeoutSeconds) else {
                return nil
            }
            return XcresultTestSpan.seconds(fromActionLogJSON: Data(json.utf8))
        #else
            return nil
        #endif
    }
}
