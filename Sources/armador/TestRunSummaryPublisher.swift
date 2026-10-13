//
//  TestRunSummaryPublisher.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The thin filesystem half of ``TestRunSummary`` / ``TestRunSummaryDestinations`` (TC-75): replace
//  `build/TestRun-<label>.json` (the run's record) and `build/TestSummary-<label>.md` (its rendering),
//  and append the same Markdown to `$GITHUB_STEP_SUMMARY` when GitHub's runner set it. All decisions
//  live in the core types; this file only calls `FileManager`.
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
    /// Writes the record as `build/TestRun-<label>.json`, then its Markdown rendering to the summary
    /// destinations — the record first, so a summary on disk always has its record beside it.
    static func publish(_ record: TestRunRecord, to destinations: TestRunSummaryDestinations) {
        do {
            try ArmadorJSON.data(record).write(to: destinations.record, options: .atomic)
            ArmadorLog.diagnostics.info("▶ record: \(destinations.record.path)")
        } catch {
            warn("could not write \(destinations.record.path): \(error.localizedDescription)")
        }
        publish(record.markdown, to: destinations)
    }

    static func publish(_ markdown: String, to destinations: TestRunSummaryDestinations) {
        let data = Data(markdown.utf8)
        do {
            try data.write(to: destinations.file, options: .atomic)
            ArmadorLog.diagnostics.info("▶ summary: \(destinations.file.path)")
        } catch {
            warn("could not write \(destinations.file.path): \(error.localizedDescription)")
        }
        guard let stepSummary = destinations.stepSummary else {
            return
        }
        do {
            try append(data, to: stepSummary)
            ArmadorLog.diagnostics.info("▶ summary: appended to \(TestRunSummaryDestinations.stepSummaryVariable)")
        } catch {
            warn("could not append to \(stepSummary.path): \(error.localizedDescription)")
        }
    }

    /// Appends, creating the file when it does not exist yet — the step's file is shared by every
    /// `armador test` pass the step runs.
    private static func append(_ data: Data, to url: URL) throws {
        let manager = FileManager.default
        if !manager.fileExists(atPath: url.path) {
            try data.write(to: url)
            return
        }
        let handle = try FileHandle(forWritingTo: url)
        defer {
            try? handle.close()
        }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    }

    private static func warn(_ message: String) {
        ArmadorLog.diagnostics.warning("⚠︎ test summary: \(message)")
    }
}
