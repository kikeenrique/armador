//
//  XcresultTestSpanPass.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test`'s read of the lane's `.xcresult` for the timing line's test time (TC-75 gap 4). The
//  parse is ``XcresultTestSpan/seconds(fromActionLogJSON:)``; this file only spawns `xcresulttool`.
//
//  Best-effort and bounded: a missing bundle, a failing or slow `xcresulttool`, or JSON of another
//  shape all come back as `nil`, which ``TestLaneTiming`` turns into the xcsift fallback or `n/a`. It
//  never throws, so it cannot change a lane's exit code. `xcresulttool` is Darwin-only, so on Linux —
//  where armador must still compile for the measures lane — there is nothing to read.
//

import ArmadorCore
import Foundation
import ReleaseCore

enum XcresultTestSpanPass {
    /// How long the read may take. The action log of a full unit lane (~5 MB) printed in under a second
    /// on every bundle measured, so this only bounds a pathological case.
    static let timeoutSeconds: TimeInterval = 30

    /// The tests' span in seconds, or `nil` when the bundle gave none.
    static func read(bundle: URL) async -> TimeInterval? {
        #if canImport(Darwin)
            guard FileManager.default.fileExists(atPath: bundle.path) else {
                return nil
            }
            guard let json = try? await Shell.run("xcrun",
                                                  XcresultTestSpan.xcrunArguments(bundle: bundle),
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
