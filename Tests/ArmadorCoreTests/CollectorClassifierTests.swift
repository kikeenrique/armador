//
//  CollectorClassifierTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("CollectorClassifier")
struct CollectorClassifierTests {
    @Test("the collectors xcodebuild spawns after a failure are recognised", arguments: [
        ("/Library/Developer/PrivateFrameworks/CoreSimulator.framework/Versions/A/XCTestDevices/bin/"
            + "simctl diagnose -l -b --timeout=600 --log-option=--last --udid=E79D161A", "simctl diagnose"),
        ("/usr/bin/log collect --device-udid E79D161A --output /tmp/x.logarchive", "log collect"),
        ("/usr/bin/log show --last 5m --predicate process == \"SpringBoard\"", "log show"),
        ("/usr/bin/sysdiagnose -f /var/tmp", "sysdiagnose"),
        ("/Applications/Xcode-26.6.app/Contents/Developer/usr/bin/xcresulttool get --format json",
         "xcresulttool")
    ])
    func recognisesCollectors(command: String, kind: String) {
        // Given: a command line of the shape TC-72's `processes.txt` carried.
        // When/Then: each is a self-bounded collector, so its presence explains the silence.
        #expect(CollectorClassifier.kind(of: command) == kind)
    }

    @Test("the processes a HANG lives in are never collectors", arguments: [
        "/Library/Developer/CoreSimulator/Devices/E79D161A/data/.../usr/bin/xctest",
        "/Library/Developer/CoreSimulator/Devices/E79D161A/data/sbin/launchd_sim",
        "/Applications/Xcode-26.6.app/Contents/Developer/usr/bin/xcodebuild test -scheme ExampleApp",
        "/usr/libexec/testmanagerd"
    ])
    func hangShapesAreNotCollectors(command: String) {
        // Given: the TC-33 signature — a wedged test host with nothing collecting anything.
        // When/Then: treating these as activity would disarm the watchdog entirely.
        #expect(CollectorClassifier.kind(of: command) == nil)
    }

    @Test("the OLDEST collector is the one reported — it owns the bound being compared against")
    func reportsTheOldestCollector() {
        // Given: two collectors alive at once, the way a per-clone `log show` can overlap the
        // `simctl diagnose` that spawned it.
        let rows = [
            ProcessRow(pid: 2, parent: 1, elapsed: 12, command: "/usr/bin/log show --last 4m"),
            ProcessRow(pid: 3, parent: 1, elapsed: 305, command: "/usr/bin/simctl diagnose --timeout=600"),
            ProcessRow(pid: 4, parent: 1, elapsed: 900, command: "/usr/sbin/cupsd -l")
        ]

        // When: the classifier picks one.
        let collector = CollectorClassifier.collector(among: rows)

        // Then: the 305 s `simctl diagnose`, not the fresher child and not the unrelated daemon.
        #expect(collector?.pid == 3)
        #expect(CollectorClassifier.collector(among: [rows[2]]) == nil)
        #expect(CollectorClassifier.collector(among: []) == nil)
    }

    @Test("a collector's argv is collapsed and elided so the deferral line stays readable")
    func condensesTheCommand() {
        // Given: the real four-clone invocation, which runs past 400 columns.
        let command = "/usr/bin/simctl\tdiagnose -l -b --timeout=600 "
            + String(repeating: "--udid=E79D161A-3333-4333-8333-333333333333 ", count: 4)

        // When/Then: one line, capped, with the elision visible.
        let condensed = CollectorClassifier.condense(command)
        #expect(condensed.count == CollectorClassifier.commandLimit + 1)
        #expect(condensed.hasSuffix("…"))
        #expect(!condensed.contains("\t"))
        #expect(CollectorClassifier.condense("simctl diagnose") == "simctl diagnose")
    }
}
