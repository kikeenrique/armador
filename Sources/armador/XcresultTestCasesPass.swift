//
//  XcresultTestCasesPass.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// `armador test`'s read of the lane's `.xcresult` test tree, for the flaky reconciliation and the run
/// summary's counts and Failed table; the parse is `XcresultTestCases`.
///
/// Best-effort and bounded: any failure is `nil`, and the summary falls back to xcsift's figures,
/// marked as such. It never throws, so it cannot change a lane's exit code; on Linux there is nothing
/// to read.
enum XcresultTestCasesPass {
    /// How long the read may take; it bounds only a pathological case.
    static let timeoutSeconds: TimeInterval = 30

    /// Every test case in the bundle, or `nil` when the bundle gave none.
    static func read(bundle: URL) async -> XcresultTestCases? {
        #if canImport(Darwin)
            guard FileManager.default.fileExists(atPath: bundle.path) else {
                return nil
            }
            guard let json = try? await Shell.run("xcrun",
                                                  XcresultTestCases.xcrunArguments(bundle: bundle),
                                                  echo: false,
                                                  stream: false,
                                                  mergeStandardError: false,
                                                  timeout: timeoutSeconds) else {
                return nil
            }
            return XcresultTestCases(testsJSON: Data(json.utf8))
        #else
            return nil
        #endif
    }
}
