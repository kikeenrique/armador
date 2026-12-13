//
//  TestRunSummaryWriter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The filesystem half of ``TestRunSummaryDestinations``: replaces the record and the summary, and
/// appends to the step summary, cut to fit GitHub's per-step limit (``StepSummarySection``).
///
/// Best-effort by contract: the exit code is all `armador test` promises, so nothing here throws. Every
/// destination is attempted, and each reports a ``TestRunSummaryWriteOutcome``.
public enum TestRunSummaryWriter {
    /// Writes the record first, so a summary on disk always has its record beside it.
    public static func write(_ record: TestRunRecord,
                             to destinations: TestRunSummaryDestinations) -> [TestRunSummaryWriteOutcome] {
        let recordOutcome: TestRunSummaryWriteOutcome
        do {
            try ArmadorJSON.data(record).write(to: destinations.record, options: .atomic)
            recordOutcome = .init(destination: .record, url: destinations.record, result: .written)
        } catch {
            recordOutcome = .init(destination: .record,
                                  url: destinations.record,
                                  result: .failed(error.localizedDescription))
        }
        return [recordOutcome] + write(markdown: record.markdown, to: destinations)
    }

    /// Replaces `build/TestSummary-<label>.md` and appends to the step summary when there is one.
    public static func write(markdown: String,
                             to destinations: TestRunSummaryDestinations) -> [TestRunSummaryWriteOutcome] {
        var outcomes: [TestRunSummaryWriteOutcome] = []
        do {
            try Data(markdown.utf8).write(to: destinations.file, options: .atomic)
            outcomes.append(.init(destination: .summary, url: destinations.file, result: .written))
        } catch {
            outcomes.append(.init(destination: .summary,
                                  url: destinations.file,
                                  result: .failed(error.localizedDescription)))
        }
        if let stepSummary = destinations.stepSummary {
            outcomes.append(append(markdown, summaryFileName: destinations.file.lastPathComponent, to: stepSummary))
        }
        return outcomes
    }

    /// Appends one section, created when the step's file does not exist yet.
    public static func append(_ markdown: String,
                              summaryFileName: String,
                              to url: URL,
                              byteLimit: Int = StepSummarySection.byteLimit) -> TestRunSummaryWriteOutcome {
        let manager = FileManager.default
        let exists = manager.fileExists(atPath: url.path)
        do {
            let attributes = exists ? try manager.attributesOfItem(atPath: url.path) : [:]
            let existing = (attributes[.size] as? NSNumber)?.intValue ?? 0
            guard let section = StepSummarySection(markdown: markdown,
                                                   summaryFileName: summaryFileName,
                                                   existingBytes: existing,
                                                   byteLimit: byteLimit) else {
                return .init(destination: .stepSummary,
                             url: url,
                             result: .failed("the step summary is full (\(existing) of \(byteLimit) bytes)"))
            }
            let data = Data(section.text.utf8)
            if exists {
                let handle = try FileHandle(forWritingTo: url)
                defer {
                    try? handle.close()
                }
                try handle.seekToEnd()
                try handle.write(contentsOf: data)
            } else {
                try data.write(to: url)
            }
            return .init(destination: .stepSummary, url: url, result: section.isTruncated ? .truncated : .written)
        } catch {
            return .init(destination: .stepSummary, url: url, result: .failed(error.localizedDescription))
        }
    }
}
