//
//  XcresultTestCasesPass.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test`'s read of the lane's `.xcresult` test tree (TC-104): which tests ran more than once,
//  for the flaky reconciliation, which are UI tests, for the TC-89 re-press scan, and every test's
//  result, duration and failure messages, for the run summary's counts and Failed table (TC-106). The
//  parse is ``XcresultTestCases/init(testsJSON:)``; this file only spawns `xcresulttool`.
//
//  Best-effort and bounded, like `XcresultTestSpanPass`: a missing bundle, a failing or slow
//  `xcresulttool`, or JSON of another shape all come back as `nil` — the flaky list then stays
//  xcsift's, marked unconfirmed, and the counts and Failed table are xcsift's, marked as from the log.
//  It never throws, so it cannot change a lane's exit code, and on Linux
//  (armador must compile there for the measures lane) there is nothing to read.
//

import ArmadorCore
import Foundation
import ReleaseCore

enum XcresultTestCasesPass {
    /// How long the read may take. The macOS unit lane's tree (~1.4 MB) printed in 1.7 s, a UI lane's
    /// in 0.06 s, so this only bounds a pathological case.
    static let timeoutSeconds: TimeInterval = 30

    /// Every test case in the bundle, or `nil` when the bundle gave none.
    static func read(bundle: URL) -> XcresultTestCases? {
        #if canImport(Darwin)
            guard FileManager.default.fileExists(atPath: bundle.path) else {
                return nil
            }
            guard let json = try? Shell.run("xcrun",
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
