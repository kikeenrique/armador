//
//  HostDiagnosticsPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  WHAT a killed run collects about the host that died, and where it puts it (TC-71). The whole point
//  of the watchdog is that the evidence finally leaves the VM: every TC-33 occurrence so far ended
//  with the build cancelled or timed out, which kills the VM *before* the artifact collector runs, so
//  the crash report that would promote *"the system shell probably crashed"* to a named `SIGABRT` has
//  never once been shipped. Turning the hang into an ordinary red step is what makes `Publishing` run;
//  this plan is what there is to publish when it does.
//
//  It writes into `build/host-diagnostics-<label>/` — under `build/`, beside the `.xcresult` and the
//  raw log, so it rides the artifact globs both services already point at that directory.
//
//  Pure: the destination, the file names, the argument vectors and the "is this crash report from THIS
//  run?" test are all decided here and unit-tested. The spawning and copying are the command layer's —
//  see `HostDiagnostics` in the `armador` target.
//

import Foundation

/// The evidence bundle an inactivity kill leaves behind, and how to produce it.
public struct HostDiagnosticsPlan: Sendable, Equatable {
    /// One command whose combined output becomes one file in the bundle.
    public struct Capture: Sendable, Equatable {
        /// File name inside ``HostDiagnosticsPlan/directory``.
        public let fileName: String
        /// Executable, resolved on `PATH` by the command layer.
        public let executable: String
        /// Argument vector — never a shell string, so nothing here can be word-split or globbed.
        public let arguments: [String]
        /// Seconds this capture may take before it is abandoned.
        ///
        /// Load-bearing, not defensive: the host this runs on is *by definition* one where something
        /// simulator-shaped is wedged, and `simctl` talks to the very `CoreSimulatorService` that may
        /// be the thing hanging. A collector that inherits the hang would defeat the watchdog.
        public let timeout: TimeInterval

        public init(fileName: String, executable: String, arguments: [String], timeout: TimeInterval) {
            self.fileName = fileName
            self.executable = executable
            self.arguments = arguments
            self.timeout = timeout
        }
    }

    /// Tail of `CoreSimulator.log` kept — 2 MB covers the whole of a CI lane's simulator traffic while
    /// keeping the artifact small enough that nobody disables the glob to save quota.
    public static let coreSimulatorLogTailBytes = 2_000_000

    /// Seconds any one capture may take. See ``Capture/timeout``.
    public static let captureTimeout: TimeInterval = 20

    /// Process names worth keeping out of a full `ps` listing.
    public static let processKeywords = [
        "xcodebuild", "xctest", "Simulator", "testmanagerd", "launchd_sim", "CoreSimulator", "SurfBoard"
    ]

    /// Directory the bundle is written to: `build/host-diagnostics-<label>/`
    /// (or `build/host-diagnostics/` for the unlabelled full run).
    public let directory: URL

    /// The host's crash-report directory, source of the `.ips` files.
    public let crashReportsDirectory: URL

    /// The host's `CoreSimulator.log`, tailed rather than copied whole.
    public let coreSimulatorLog: URL

    /// Only crash reports at least this recent are copied — a persistent runner accumulates months of
    /// unrelated `.ips` files, and shipping them all would bury the one that matters.
    public let since: Date

    /// The commands to run, in the order they should run.
    ///
    /// `ps` comes first and the whole set runs BEFORE the SIGTERM, so the listing describes the world
    /// as it was stuck — a picture taken after the kill would be of the wreckage, not the hang.
    public var captures: [Capture] {
        [
            Capture(fileName: "processes.txt",
                    executable: "ps",
                    arguments: ["-Ao", "pid,ppid,pgid,stat,etime,command"],
                    timeout: Self.captureTimeout),
            Capture(fileName: "booted-devices.txt",
                    executable: "xcrun",
                    arguments: ["simctl", "list", "devices", "booted"],
                    timeout: Self.captureTimeout),
            Capture(fileName: "core-simulator.log",
                    executable: "tail",
                    arguments: ["-c", String(Self.coreSimulatorLogTailBytes), coreSimulatorLog.path],
                    timeout: Self.captureTimeout)
        ]
    }

    /// - Parameters:
    ///   - label: the run's result-bundle label, so parallel lanes never share a directory.
    ///   - buildDir: the repo's `build/` directory.
    ///   - homeDirectory: the user home the host's logs live under.
    ///   - since: the moment the run started; older crash reports are ignored.
    public init(label: String, buildDir: URL, homeDirectory: URL, since: Date) {
        directory = Self.directoryURL(label: label, buildDir: buildDir)
        crashReportsDirectory = homeDirectory
            .appendingPathComponent("Library/Logs/DiagnosticReports")
        coreSimulatorLog = homeDirectory
            .appendingPathComponent("Library/Logs/CoreSimulator/CoreSimulator.log")
        self.since = since
    }

    /// Where a run's bundle lives, without building a whole plan for it — the same shape as
    /// ``TestInvocation/resultBundleURL(label:buildDir:)``, so `ResultsArchivePlan` can name the
    /// directory it archives from exactly the string the watchdog writes to, and the naming stays
    /// in ONE place.
    public static func directoryURL(label: String, buildDir: URL) -> URL {
        let name = label.isEmpty ? "host-diagnostics" : "host-diagnostics-\(label)"
        return buildDir.appendingPathComponent(name)
    }

    /// Keep only the `ps` lines worth reading: the header, plus any process whose command names one of
    /// ``processKeywords``. `ps`' own line is dropped — it is always the last thing the collector ran
    /// and never part of the failure.
    public static func relevantProcessLines(from output: String) -> [String] {
        let lines = output.split(whereSeparator: \.isNewline).map(String.init)
        guard let header = lines.first else {
            return []
        }
        let matches = lines.dropFirst().filter { line in
            guard !line.contains("ps -Ao") else {
                return false
            }
            return processKeywords.contains { line.contains($0) }
        }
        return [header] + matches
    }

    /// Whether a crash report with this modification date belongs to this run.
    public func copiesCrashReport(modifiedAt date: Date) -> Bool {
        date >= since
    }
}
