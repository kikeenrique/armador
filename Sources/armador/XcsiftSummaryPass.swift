//
//  XcsiftSummaryPass.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test`'s second, internal xcsift pass (TC-75): the saved raw log read again as a `-f json`
//  document, kept as DATA for the timing line, the near-allowance warning and the run summary. Its
//  output is never printed — the lane log keeps showing only the TOON pass. The flags are
//  ``TestInvocation/xcsiftSummaryArguments``; the parse is ``XcsiftTestReport/parse(_:)``. Like the TOON
//  pass, it reads the log only up to xcodebuild's terminal marker (``XcodebuildOutputBoundary``), so
//  Tuist's post-run lines under via-tuist feed none of the timing, near-allowance, flaky or summary data.
//

import ArmadorCore
import Foundation
import ReleaseCore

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
                                         inputLineFilter: XcodebuildOutputBoundary())
        } catch let error as CommandError {
            output = error.output
        } catch {
            return nil
        }
        return XcsiftTestReport.parse(output)
    }
}
