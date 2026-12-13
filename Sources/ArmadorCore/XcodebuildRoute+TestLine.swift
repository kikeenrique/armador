//
//  XcodebuildRoute+TestLine.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// `armador test`'s run itself, `<program> … 2>&1 | tee <raw log>` — the one place the test line's
/// output reaches the console and the saved raw log, so redacting it here redacts both copies as they
/// stream. Nothing parses this stream live; the xcsift passes read the saved log after the run.
extension XcodebuildRoute {
    /// The line filter on the test line's stream: ``PresignedURLRedactingFilter`` on the via-tuist route,
    /// whose `--verbose` output carries Tuist's presigned storage URLs; none on the direct route, whose
    /// output is xcodebuild's alone and passes through a plain OS pipe.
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
