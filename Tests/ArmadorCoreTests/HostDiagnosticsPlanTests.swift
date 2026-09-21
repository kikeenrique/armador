//
//  HostDiagnosticsPlanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("HostDiagnosticsPlan")
struct HostDiagnosticsPlanTests {
    private let buildDir = URL(fileURLWithPath: "/repo/build")
    private let home = URL(fileURLWithPath: "/ci-home")
    private let start = Date(timeIntervalSince1970: 1_757_337_600)

    private func makePlan(label: String = "Snapshot-visionOS") -> HostDiagnosticsPlan {
        HostDiagnosticsPlan(label: label, buildDir: buildDir, homeDirectory: home, since: start)
    }

    @Test("the bundle lands under build/, beside the .xcresult the artifact globs already collect")
    func directoryIsUnderBuild() {
        // Given/When: a labelled run.
        let plan = makePlan()

        // Then: `build/host-diagnostics-<label>/` — per label, so parallel lanes never collide.
        #expect(plan.directory.path == "/repo/build/host-diagnostics-Snapshot-visionOS")
    }

    @Test("the unlabelled full run gets an unsuffixed directory")
    func unlabelledDirectory() {
        // Given/When/Then: mirrors `TestInvocation`'s empty-label convention.
        #expect(makePlan(label: "").directory.path == "/repo/build/host-diagnostics")
    }

    @Test("the directory can be named without a plan — the archive asks for it by label alone")
    func directoryURLWithoutAPlan() {
        // Given/When: only a label and a build dir, the way `ResultsArchivePlan` knows them.
        let named = HostDiagnosticsPlan.directoryURL(label: "Snapshot-visionOS", buildDir: buildDir)

        // Then: identical to what a full plan would write to, and the empty label still unsuffixed.
        #expect(named == makePlan().directory)
        #expect(HostDiagnosticsPlan.directoryURL(label: "", buildDir: buildDir).path
            == "/repo/build/host-diagnostics")
    }

    @Test("the host log locations are the ones both CI services already glob")
    func hostLogLocations() {
        // Given/When: a plan.
        let plan = makePlan()

        // Then: the same two paths TC-33's temporary Codemagic instrumentation names.
        #expect(plan.crashReportsDirectory.path == "/ci-home/Library/Logs/DiagnosticReports")
        #expect(plan.coreSimulatorLog.path == "/ci-home/Library/Logs/CoreSimulator/CoreSimulator.log")
        #expect(plan.simulatorLogsDirectory.path == "/ci-home/Library/Logs/CoreSimulator")
        // Resolved from the process's own home, never a literal — no machine-local path in the repo.
        #expect(plan.xcTestDevicesSet.path == "/ci-home/Library/Developer/XCTestDevices")
    }

    @Test("the captures are ps, memory, BOTH booted-device sets and a bounded CoreSimulator tail")
    func captures() {
        // Given/When: the capture list.
        let captures = makePlan().captures

        // Then: ps first (the world as it was stuck), and no capture may run unbounded on a wedged host.
        #expect(captures.map(\.fileName) == [
            "processes.txt",
            "memory.txt",
            "booted-devices.txt",
            "booted-devices-xctestdevices.txt",
            "core-simulator.log"
        ])
        #expect(captures[0].executable == "ps")
        #expect(captures[1].executable == "vm_stat")
        #expect(captures[4].arguments == ["-c", "2000000", "/ci-home/Library/Logs/CoreSimulator/CoreSimulator.log"])
        #expect(captures.allSatisfy { $0.timeout > 0 })
    }

    @Test("the ps format carries rss and %mem, so memory pressure can be settled instead of guessed")
    func processFormatCarriesMemory() {
        // Given/When: the `ps` capture. TC-72's listing had no RSS column at all, which is why the
        // 18 GB hypothesis could be neither shown nor excluded from the bundle.
        let arguments = makePlan().captures[0].arguments

        // Then: the columns are there, and `vm_stat` gives the host-wide side of the same question.
        #expect(arguments == ["-Ao", "pid,ppid,pgid,stat,etime,rss,%mem,command"])
    }

    @Test("both device sets are listed — xcodebuild's clones live in its PRIVATE one")
    func bothDeviceSetsAreListed() {
        // Given/When: the two `simctl list` captures.
        let captures = makePlan().captures

        // Then: the default set, then `--set ~/Library/Developer/XCTestDevices`, which is the set every
        // clone in TC-72 was booted in while `booted-devices.txt` showed four empty runtime headers.
        #expect(captures[2].arguments == ["simctl", "list", "devices", "booted"])
        #expect(captures[3].arguments == [
            "simctl",
            "--set",
            "/ci-home/Library/Developer/XCTestDevices",
            "list",
            "devices",
            "booted"
        ])
        #expect(captures[2].executable == "xcrun")
        #expect(captures[3].executable == "xcrun")
    }

    @Test("every booted clone contributes a bounded tail of its own system.log")
    func cloneLogCaptures() {
        // Given: the four clones of the 2026-09-08 flat pass, as `simctl list devices booted` prints
        // them — one runtime header, then `<name> (<UDID>) (Booted)`.
        let listing = """
        == Devices ==
        -- iOS 26.0 --
            Clone 1 of iPhone 17 Pro (exampleapp) (1A45CAEA-1111-4111-8111-111111111111) (Booted)
            Clone 2 of iPhone 17 Pro (exampleapp) (0CB4CE07-2222-4222-8222-222222222222) (Booted)
            Clone 3 of iPhone 17 Pro (exampleapp) (E79D161A-3333-4333-8333-333333333333) (Booted)
            Clone 4 of iPhone 17 Pro (exampleapp) (BF8A0E20-4444-4444-8444-444444444444) (Booted)
        -- visionOS 26.0 --
        """

        // When: the plan reads the UDIDs and names a capture for each.
        let udids = HostDiagnosticsPlan.bootedUDIDs(from: listing)
        let capture = makePlan().cloneLogCapture(udid: "E79D161A-3333-4333-8333-333333333333")

        // Then: four clones, none of them confused with the parenthesised worktree tag in the NAME,
        // and each log is the file where SpringBoard records why it denied a launch.
        #expect(udids.count == 4)
        #expect(udids[2] == "E79D161A-3333-4333-8333-333333333333")
        #expect(capture.fileName == "clone-E79D161A-3333-4333-8333-333333333333-system.log")
        #expect(capture.executable == "tail")
        #expect(capture.arguments == [
            "-c",
            "2000000",
            "/ci-home/Library/Logs/CoreSimulator/"
                + "E79D161A-3333-4333-8333-333333333333/system.log"
        ])
        #expect(capture.timeout == HostDiagnosticsPlan.captureTimeout)
    }

    @Test("a listing with nothing booted yields no clone captures at all")
    func noBootedClones() {
        // Given: exactly what TC-72's `booted-devices.txt` contained — headers and no devices. On a
        // healthy developer host this is also the normal case, and it must cost nothing.
        let empty = """
        == Devices ==
        -- iOS 26.0 --
        -- visionOS 26.0 --
        """

        // When/Then: no UDIDs, so no per-clone files; a shutdown device is not collected either.
        #expect(HostDiagnosticsPlan.bootedUDIDs(from: empty).isEmpty)
        #expect(HostDiagnosticsPlan.bootedUDIDs(from: "").isEmpty)
        #expect(HostDiagnosticsPlan.bootedUDIDs(
            from: "    iPhone 17 Pro (1A45CAEA-1111-4111-8111-111111111111) (Shutdown)"
        )
        .isEmpty)
    }

    @Test("only crash reports from this run are copied")
    func crashReportCutoff() {
        // Given: a plan whose run started at `start`.
        let plan = makePlan()

        // When/Then: a persistent runner's older reports are left behind; this run's are taken.
        #expect(!plan.copiesCrashReport(modifiedAt: start.addingTimeInterval(-1)))
        #expect(plan.copiesCrashReport(modifiedAt: start))
        #expect(plan.copiesCrashReport(modifiedAt: start.addingTimeInterval(60)))
    }

    @Test("the ps listing keeps the header and the simulator/test processes, and drops its own line")
    func processFiltering() {
        // Given: a `ps -Ao` listing of the shape a CI VM produces.
        let output = """
          PID  PPID  PGID STAT     ELAPSED COMMAND
         6019  6010  6019 S       00:27:26 /Applications/Xcode-26.6.app/Contents/Developer/usr/bin/xcodebuild test
         7112     1  7112 S       00:12:03 /Library/Developer/CoreSimulator/Devices/…/xctest
          420     1   420 S       01:02:03 /Applications/Xcode-26.6.app/Contents/Developer/…/Simulator.app
          931     1   931 S       00:31:00 /usr/sbin/cupsd -l
        12001 11999 12001 R       00:00:00 ps -Ao pid,ppid,pgid,stat,etime,rss,%mem,command
        """

        // When: the plan filters it.
        let lines = HostDiagnosticsPlan.relevantProcessLines(from: output)

        // Then: header + the three relevant processes; `cupsd` and the collector's own `ps` are gone.
        #expect(lines.count == 4)
        #expect(lines[0].contains("COMMAND"))
        #expect(lines.contains { $0.contains("xcodebuild test") })
        #expect(lines.contains { $0.contains("xctest") })
        #expect(lines.contains { $0.contains("Simulator.app") })
        #expect(!lines.contains { $0.contains("cupsd") })
        #expect(!lines.contains { $0.contains("ps -Ao") })
    }

    @Test("the ps listing keeps Device Hub too — Xcode 27's simulator host GUI")
    func deviceHubIsKept() {
        // Given: a listing from a host on Xcode 27, where no process is named `Simulator`.
        let output = """
          PID  PPID  PGID STAT     ELAPSED COMMAND
          511     1   511 S       01:02:03 /Applications/Xcode-27.0.0.app/…/DeviceHub.app/Contents/MacOS/DeviceHub
          931     1   931 S       00:31:00 /usr/sbin/cupsd -l
        """

        // When: the plan filters it.
        let lines = HostDiagnosticsPlan.relevantProcessLines(from: output)

        // Then: the GUI holding the render server survives the filter; the unrelated daemon does not.
        #expect(lines.count == 2)
        #expect(lines.contains { $0.contains("DeviceHub") })
        #expect(!lines.contains { $0.contains("cupsd") })
    }

    @Test("an empty ps listing yields nothing rather than a crash")
    func emptyProcessListing() {
        // Given/When/Then: the collector runs on a host that is already misbehaving; it must not throw.
        #expect(HostDiagnosticsPlan.relevantProcessLines(from: "").isEmpty)
    }
}
