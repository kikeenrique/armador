//
//  HostDiagnostics.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The filesystem-and-processes half of ``HostDiagnosticsPlan`` (TC-71): run the captures, copy this
//  run's crash reports, tail the CoreSimulator log. All decisions live in the plan; this file only
//  calls `Shell` and `FileManager`.
//
//  BEST-EFFORT BY CONTRACT, like `ResultsArchive`. It runs on a host that is already misbehaving, at
//  the moment the watchdog has decided to kill a lane — so nothing here may throw, block for long, or
//  change the exit code. Every capture is individually timed out and individually recoverable: a
//  wedged `simctl` costs that one file, not the bundle.
//

import ArmadorCore
import Foundation
import ReleaseCore

enum HostDiagnostics {
    /// Collect the bundle and return its directory, or `nil` if not even the directory could be made.
    ///
    /// Called BEFORE the SIGTERM so `processes.txt` describes the world as it was stuck rather than
    /// the wreckage after the kill.
    @discardableResult
    static func collect(_ plan: HostDiagnosticsPlan, cause: String) -> URL? {
        let manager = FileManager.default
        do {
            try manager.createDirectory(at: plan.directory, withIntermediateDirectories: true)
        } catch {
            warn("could not create \(plan.directory.path): \(error.localizedDescription)")
            return nil
        }
        print("▶ host diagnostics → \(plan.directory.path)")

        write(cause + "\n", to: plan.directory.appendingPathComponent("cause.txt"))
        var listings: [String] = []
        for capture in plan.captures {
            let output = run(capture, into: plan.directory)
            if capture.fileName == HostDiagnosticsPlan.bootedDevicesFile
                || capture.fileName == HostDiagnosticsPlan.bootedTestDevicesFile {
                listings.append(output)
            }
        }
        collectCloneLogs(plan, listings: listings)
        copyCrashReports(plan, manager: manager)
        return plan.directory
    }

    /// One bounded `system.log` tail per booted clone, from BOTH device sets (TC-72). A host with
    /// nothing booted contributes nothing and says so — the empty case is the normal one on a healthy
    /// developer machine, not a failure of the collector.
    private static func collectCloneLogs(_ plan: HostDiagnosticsPlan, listings: [String]) {
        var seen: Set<String> = []
        let udids = listings.flatMap { HostDiagnosticsPlan.bootedUDIDs(from: $0) }
            .filter { seen.insert($0).inserted }
        for udid in udids {
            run(plan.cloneLogCapture(udid: udid), into: plan.directory)
        }
        print("· booted clones with a system log: \(udids.count)")
    }

    /// Run one capture, write its output and hand it back — the two device listings decide which
    /// per-clone logs follow. `processes.txt` is filtered by the plan: a full `ps -A` on a CI VM is
    /// hundreds of irrelevant lines, and the point is to see what is still alive.
    @discardableResult
    private static func run(_ capture: HostDiagnosticsPlan.Capture, into directory: URL) -> String {
        let destination = directory.appendingPathComponent(capture.fileName)
        var output: String
        do {
            output = try Shell.run(capture.executable,
                                   capture.arguments,
                                   echo: false,
                                   stream: false,
                                   timeout: capture.timeout)
        } catch let error as CommandError {
            // Partial output from a timed-out or failing capture is still evidence — keep it and say so.
            output = error.output + "\n[armador] \(capture.executable) exited \(error.exitCode)\n"
        } catch {
            output = "[armador] \(capture.executable) could not run: \(error.localizedDescription)\n"
        }
        if capture.fileName == "processes.txt" {
            output = HostDiagnosticsPlan.relevantProcessLines(from: output).joined(separator: "\n") + "\n"
        }
        write(output, to: destination)
        return output
    }

    /// Copy the crash reports written since the run started. Everything older belongs to some earlier
    /// build on a persistent runner and would only bury the one report that matters.
    private static func copyCrashReports(_ plan: HostDiagnosticsPlan, manager: FileManager) {
        guard let entries = try? manager.contentsOfDirectory(
            at: plan.crashReportsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsSubdirectoryDescendants]
        ) else {
            return // No reports directory on this host, or unreadable: not an error worth a line.
        }
        let destination = plan.directory.appendingPathComponent("DiagnosticReports")
        var copied = 0
        for entry in entries where entry.pathExtension == "ips" {
            guard let modified = try? entry.resourceValues(forKeys: [.contentModificationDateKey])
                .contentModificationDate,
                plan.copiesCrashReport(modifiedAt: modified) else {
                continue
            }
            if copied == 0 {
                try? manager.createDirectory(at: destination, withIntermediateDirectories: true)
            }
            let target = destination.appendingPathComponent(entry.lastPathComponent)
            try? manager.removeItem(at: target)
            do {
                try manager.copyItem(at: entry, to: target)
                copied += 1
            } catch {
                warn("could not copy \(entry.lastPathComponent): \(error.localizedDescription)")
            }
        }
        print("· crash reports since run start: \(copied)")
    }

    private static func write(_ contents: String, to url: URL) {
        do {
            try contents.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            warn("could not write \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    private static func warn(_ message: String) {
        FileHandle.standardError.write(Data("⚠︎ host diagnostics: \(message)\n".utf8))
    }
}
