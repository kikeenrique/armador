//
//  XcodebuildRoute+TestLine.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test`'s run itself: `<program> … 2>&1 | tee <raw log>`, the one place the test line's output
//  reaches the console (`tee`'s stdout, which `Shell.pipe` echoes to stderr) and the saved raw log. On the
//  via-tuist route Tuist's `--verbose` HTTP debug lines are in that stream, presigned storage URLs among
//  them, so every line goes through ``PresignedURLRedactingFilter`` before `tee` — both copies are
//  redacted as they stream. The direct route keeps the plain OS pipe it always ran, byte for byte.
//
//  Nothing parses this stream live: the xcsift passes read the saved raw log after the run, through
//  `XcodebuildOutputBoundary`, and see the same bytes the post-run file redaction used to leave there.
//

import Foundation
import ReleaseCore

extension XcodebuildRoute {
    /// The line filter on the test line's stream: ``PresignedURLRedactingFilter`` on the via-tuist route,
    /// whose output carries Tuist's presigned URLs; none on the direct route, whose output is xcodebuild's
    /// alone and passes through a plain OS pipe, as before the option existed.
    public var testLineFilter: (any ShellLineFilter)? {
        switch self {
        case .direct:
            nil
        case .viaTuist:
            PresignedURLRedactingFilter()
        }
    }

    /// Runs `launch` (``command(for:)``) as `<program> … 2>&1 | tee <rawLog>` through ``testLineFilter``.
    ///
    /// - Returns: the console copy — `tee`'s output, as written to this process's stderr.
    /// - Throws: `CommandError` for the producer's non-zero exit (the run's verdict) or `tee`'s; anything
    ///   else `Shell.pipe` throws (a child that could not be spawned).
    @discardableResult
    public func teeTestLine(_ launch: (program: String, arguments: [String]),
                            into rawLog: URL) async throws -> String {
        try await Shell.pipe(launch.program,
                             launch.arguments,
                             into: "tee",
                             [rawLog.path],
                             lineFilter: testLineFilter)
    }
}
