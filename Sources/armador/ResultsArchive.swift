//
//  ResultsArchive.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The thin filesystem half of ``ResultsArchivePlan`` (TC-50): copy this run's `.xcresult`, raw log and
//  Markdown run summary to the runner-local archive, then prune run directories past the retention
//  window. All decisions live in the plan; this file only calls `FileManager`. `copyItem` is
//  recursive, so the `.xcresult` bundle directory needs no special case. A source that does not exist
//  (no summary because the run never reached it, no bundle because the build failed) is skipped.
//
//  BEST-EFFORT BY CONTRACT. The tests' exit code is the only thing `armador test` promises, so nothing
//  here can fail a run: every step is wrapped, a failure prints one `⚠︎` line and the run continues —
//  the same posture as the sim-reset steps' tolerated failures.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

enum ResultsArchive {
    /// Archive the finished run's artifacts and prune old runs. A no-op when the plan is `nil`
    /// (no `--archive-results` on the invocation) — the local developer loop is untouched.
    static func perform(_ plan: ResultsArchivePlan?) {
        guard let plan else {
            return
        }
        // Identifiability: every archiving run states its destination in the log, so a CI or local
        // invocation is self-describing about whether and where it archived.
        ArmadorLog.output.info("▶ results archive → \(plan.runDirectory.path)")
        let manager = FileManager.default
        do {
            try manager.createDirectory(at: plan.runDirectory, withIntermediateDirectories: true)
        } catch {
            warn("could not create \(plan.runDirectory.path): \(error.localizedDescription)")
            return
        }
        for source in plan.sources where manager.fileExists(atPath: source.path) {
            let destination = plan.destination(for: source)
            do {
                // Replace, don't accumulate: a re-run of the same attempt overwrites its own name.
                try? manager.removeItem(at: destination)
                try manager.copyItem(at: source, to: destination)
                ArmadorLog.output.info("· archived \(source.lastPathComponent) → \(destination.path)")
            } catch {
                warn("could not archive \(source.lastPathComponent): \(error.localizedDescription)")
            }
        }
        prune(plan, manager: manager)
    }

    /// Delete run directories older than the retention window. Never runs when the root is missing,
    /// and only ever removes URLs the plan selected from the root's own (non-recursive) listing.
    private static func prune(_ plan: ResultsArchivePlan, manager: FileManager) {
        guard manager.fileExists(atPath: plan.root.path) else {
            return
        }
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]
        guard let contents = try? manager.contentsOfDirectory(at: plan.root,
                                                              includingPropertiesForKeys: keys,
                                                              options: [.skipsSubdirectoryDescendants]) else {
            warn("could not list \(plan.root.path) — skipping prune")
            return
        }
        let entries = contents.compactMap { url -> ResultsArchivePlan.DirectoryEntry? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  let isDirectory = values.isDirectory,
                  let isSymbolicLink = values.isSymbolicLink,
                  let modified = values.contentModificationDate else {
                return nil // Unreadable entry: leave it alone rather than guess.
            }
            return ResultsArchivePlan.DirectoryEntry(url: url,
                                                     isDirectory: isDirectory,
                                                     isSymbolicLink: isSymbolicLink,
                                                     modificationDate: modified)
        }
        for stale in plan.pruneCandidates(entries: entries) {
            do {
                try manager.removeItem(at: stale)
                ArmadorLog.output.info("· pruned \(stale.lastPathComponent) (older than 7 days)")
            } catch {
                warn("could not prune \(stale.path): \(error.localizedDescription)")
            }
        }
    }

    private static func warn(_ message: String) {
        ArmadorLog.diagnostics.warning("⚠︎ results archive: \(message)")
    }
}
