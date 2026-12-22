//
//  XcsiftSummaryPass.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// `armador test`'s second, silent xcsift pass: the saved log read as JSON data for the timing line,
/// the near-allowance warning and the run summary, never printed.
///
/// Like the printed pass it reads up to xcodebuild's terminal marker and, after it, only the clones'
/// result lines (`XcodebuildOutputBoundary`), so Tuist's post-run lines feed none of that data.
enum XcsiftSummaryPass {
    /// The parsed document, or `nil` when the log is missing or empty (a run stopped before xcodebuild
    /// printed anything — xcsift would only print a usage error) or the output is not a document.
    ///
    /// Never throws: xcsift exiting non-zero still leaves its stdout in the error, and that is read too.
    static func read(rawLog: URL, arguments: [String]) async -> XcsiftTestReport? {
        let size = (try? FileManager.default.attributesOfItem(atPath: rawLog.path)[.size] as? Int) ?? 0
        guard size > 0 else {
            return nil
        }
        let output: String
        do {
            output = try await Shell.run("xcsift",
                                         arguments,
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false,
                                         input: rawLog,
                                         inputLineFilter: XcodebuildOutputBoundary(afterMarker: .testResults))
        } catch let error as CommandError {
            output = error.output
        } catch {
            return nil
        }
        return XcsiftTestReport.parse(output)
    }
}
