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
    }

    @Test("the captures are ps, booted devices and a bounded CoreSimulator tail — each timed out")
    func captures() {
        // Given/When: the capture list.
        let captures = makePlan().captures

        // Then: ps first (the world as it was stuck), and no capture may run unbounded on a wedged host.
        #expect(captures.map(\.fileName) == ["processes.txt", "booted-devices.txt", "core-simulator.log"])
        #expect(captures[0].executable == "ps")
        #expect(captures[1].arguments == ["simctl", "list", "devices", "booted"])
        #expect(captures[2].arguments == ["-c", "2000000", "/ci-home/Library/Logs/CoreSimulator/CoreSimulator.log"])
        #expect(captures.allSatisfy { $0.timeout > 0 })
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
        12001 11999 12001 R       00:00:00 ps -Ao pid,ppid,pgid,stat,etime,command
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

    @Test("an empty ps listing yields nothing rather than a crash")
    func emptyProcessListing() {
        // Given/When/Then: the collector runs on a host that is already misbehaving; it must not throw.
        #expect(HostDiagnosticsPlan.relevantProcessLines(from: "").isEmpty)
    }
}
