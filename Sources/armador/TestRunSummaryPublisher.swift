//
//  TestRunSummaryPublisher.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The thin printing half of ``TestRunSummaryWriter`` (TC-75): the writer replaces
//  `build/TestRun-<label>.json` and `build/TestSummary-<label>.md` and appends to GitHub's step summary
//  when there is one; this file prints one status line per destination. All decisions live in the core
//  types.
//
//  BEST-EFFORT BY CONTRACT, like `ResultsArchive`: the run's exit code is the only thing `armador test`
//  promises, so a summary that cannot be written prints one `⚠︎` line and the run goes on to exit
//  exactly as it would have.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

enum TestRunSummaryPublisher {
    /// Writes the record, its Markdown rendering and the step-summary section, and prints what happened.
    static func publish(_ record: TestRunRecord, to destinations: TestRunSummaryDestinations) {
        for outcome in TestRunSummaryWriter.write(record, to: destinations) {
            ArmadorLog.diagnostics.log(level: outcome.isFailure ? .warning : .info, "\(outcome.line)")
        }
    }
}
