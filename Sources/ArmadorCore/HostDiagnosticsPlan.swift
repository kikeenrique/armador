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
//  Three of the captures are here because TC-72's triage ran into their absence (2026-09-08):
//  `booted-devices.txt` used to read only the DEFAULT device set, so it came back with four empty
//  runtime headers while four of xcodebuild's clones were booted in its private
//  `~/Library/Developer/XCTestDevices` set — both sets are listed now; the `ps` format carried no
//  `rss`, so the memory hypothesis could not be settled at all — it does now, beside one `vm_stat`;
//  and nothing captured a clone's own `system.log`, which is where `SpringBoard` states WHY it denied
//  a launch, so every booted clone in either set now contributes a bounded tail of it.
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
    ///
    /// Both simulator host GUIs are listed: `Simulator` up to Xcode 26, `DeviceHub` from 27. armador
    /// opens neither (it boots headless through `simctl`, 2026-09-19), but a human's own open GUI holds
    /// the render server — a capture that named only the old one would drop the very process to blame.
    public static let processKeywords = [
        "xcodebuild", "xctest", "Simulator", "DeviceHub", "testmanagerd", "launchd_sim", "CoreSimulator",
        "SurfBoard"
    ]

    /// The booted devices of the DEFAULT set — what `armador run`/`shot` and a developer's Simulator
    /// use.
    public static let bootedDevicesFile = "booted-devices.txt"

    /// The booted devices of xcodebuild's private set — where a test lane's clones actually live.
    public static let bootedTestDevicesFile = "booted-devices-xctestdevices.txt"

    /// Directory the bundle is written to: `build/host-diagnostics-<label>/`
    /// (or `build/host-diagnostics/` for the unlabelled full run).
    public let directory: URL

    /// The host's crash-report directory, source of the `.ips` files.
    public let crashReportsDirectory: URL

    /// The host's `CoreSimulator.log`, tailed rather than copied whole.
    public let coreSimulatorLog: URL

    /// xcodebuild's PRIVATE device set (TC-72). Every clone a UI lane runs on lives here, not in the
    /// default set — which is why `simctl list devices booted` with no `--set` came back with four
    /// empty runtime headers while four clones were booted and one of them was refusing a launch.
    public let xcTestDevicesSet: URL

    /// Where each simulator's own `system.log` lives, per UDID. That file is where `SpringBoard`
    /// records why it denied a launch, so it is the one capture that would have made TC-72's triage
    /// conclusive — xcodebuild was already collecting it, and the watchdog killed the collection.
    public let simulatorLogsDirectory: URL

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
                    arguments: ["-Ao", "pid,ppid,pgid,stat,etime,rss,%mem,command"],
                    timeout: Self.captureTimeout),
            Capture(fileName: "memory.txt",
                    executable: "vm_stat",
                    arguments: [],
                    timeout: Self.captureTimeout),
            Capture(fileName: Self.bootedDevicesFile,
                    executable: "xcrun",
                    arguments: ["simctl", "list", "devices", "booted"],
                    timeout: Self.captureTimeout),
            Capture(fileName: Self.bootedTestDevicesFile,
                    executable: "xcrun",
                    arguments: ["simctl", "--set", xcTestDevicesSet.path, "list", "devices", "booted"],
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
        simulatorLogsDirectory = homeDirectory
            .appendingPathComponent("Library/Logs/CoreSimulator")
        xcTestDevicesSet = homeDirectory
            .appendingPathComponent("Library/Developer/XCTestDevices")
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

    /// The UDIDs in a `simctl list devices booted` listing, in the order they appear.
    ///
    /// The listing is `<name> (<UDID>) (Booted)` under a runtime header; a host with nothing booted
    /// prints the headers and no device lines, which is exactly what TC-72's `booted-devices.txt`
    /// contained — hence the second listing over the private set rather than a fix to the parsing.
    public static func bootedUDIDs(from output: String) -> [String] {
        output.split(whereSeparator: \.isNewline).compactMap { line -> String? in
            guard line.contains("(Booted)") else {
                return nil
            }
            return line.split { $0 == "(" || $0 == ")" }
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .first { isUDID($0) }
        }
    }

    /// A CoreSimulator UDID: `8-4-4-4-12` hex. Strict on purpose — a device *name* can hold
    /// parenthesised text too (this repo's own devices are named `iPhone 17 Pro (<worktree>)`).
    private static func isUDID(_ candidate: String) -> Bool {
        let groups = candidate.split(separator: "-", omittingEmptySubsequences: false)
        guard groups.map(\.count) == [8, 4, 4, 4, 12] else {
            return false
        }
        return groups.allSatisfy { $0.allSatisfy(\.isHexDigit) }
    }

    /// Whether a crash report with this modification date belongs to this run.
    public func copiesCrashReport(modifiedAt date: Date) -> Bool {
        date >= since
    }

    /// The per-clone capture: a bounded tail of that simulator's own `system.log`.
    ///
    /// - Parameter udid: a booted device's UDID, as ``bootedUDIDs(from:)`` read it out of either
    ///   `simctl list devices booted` listing.
    public func cloneLogCapture(udid: String) -> Capture {
        let source = simulatorLogsDirectory
            .appendingPathComponent(udid)
            .appendingPathComponent("system.log")
        return Capture(fileName: "clone-\(udid)-system.log",
                       executable: "tail",
                       arguments: ["-c", String(Self.coreSimulatorLogTailBytes), source.path],
                       timeout: Self.captureTimeout)
    }
}
