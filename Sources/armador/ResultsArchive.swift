//
//  ResultsArchive.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// The filesystem half of `ResultsArchivePlan`, which makes every decision
/// (specs/build-and-commands.md § Runner-local results archive).
///
/// Best-effort: nothing here can fail a run, so each failure prints one `⚠︎` line and the run goes on.
enum ResultsArchive {
    /// Archives the finished run's artifacts and prunes old runs; a no-op without `--archive-results`.
    static func perform(_ plan: ResultsArchivePlan?) {
        guard let plan else {
            return
        }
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

    /// Deletes run directories older than the retention window, only ever URLs the plan selected from
    /// the root's own non-recursive listing.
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
