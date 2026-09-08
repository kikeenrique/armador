//
//  ProcessRowTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("ProcessRow")
struct ProcessRowTests {
    /// A `ps -Ao pid=,ppid=,etime=,command=` listing of the shape TC-72's incident produced: the
    /// xcodebuild that owns the run, its `simctl diagnose` grandchild, one unrelated daemon, and a
    /// clone's `launchd_sim` (which is NOT a child of xcodebuild — CoreSimulator owns it).
    private let listing = """
     65263 65010    07:45 /Applications/Xcode-26.6.app/Contents/Developer/usr/bin/xcodebuild test
     66815 65263    05:06 /usr/bin/xcrun simctl diagnose
     66819 66815    05:05 /Library/Developer/PrivateFrameworks/CoreSimulator.framework/…/simctl diagnose -l -b
     65855     1    06:52 /Library/Developer/CoreSimulator/Devices/E79D161A/data/sbin/launchd_sim
       931     1 01:02:03 /usr/sbin/cupsd -l
    """

    @Test("a headerless ps listing parses into pid, parent, elapsed and the full command line")
    func parsesTheListing() {
        // Given/When: the captured listing.
        let rows = ProcessRow.parse(listing)

        // Then: every row is read, and the command keeps its own spaces.
        #expect(rows.count == 5)
        #expect(rows[0].pid == 65263)
        #expect(rows[0].parent == 65010)
        #expect(rows[0].elapsed == 465)
        #expect(rows[0].command.hasSuffix("xcodebuild test"))
        #expect(rows[4].elapsed == 3723)
    }

    @Test("garbage lines are dropped rather than thrown on — this runs while a lane is being killed")
    func garbageIsDropped() {
        // Given/When/Then: a truncated read, a header, and an empty listing all yield what they can.
        #expect(ProcessRow.parse("").isEmpty)
        #expect(ProcessRow.parse("  PID  PPID ELAPSED COMMAND\n").isEmpty)
        #expect(ProcessRow.parse("65263 65010 07:45\n").isEmpty)
    }

    @Test("elapsed times parse in all three ps formats", arguments: [
        ("00:07", TimeInterval(7)), ("05:05", TimeInterval(305)), ("07:45", TimeInterval(465)),
        ("01:02:03", TimeInterval(3723)), ("2-03:04:05", TimeInterval(183_845))
    ])
    func elapsedFormats(raw: String, expected: TimeInterval) {
        // Given/When/Then: `[[dd-]hh:]mm:ss`, the only shapes `ps` prints.
        #expect(ProcessRow.seconds(fromElapsed: raw) == expected)
    }

    @Test("an elapsed value that is not a ps time is rejected", arguments: ["", "x:07", "7", "1-2"])
    func rejectsNonTimes(raw: String) {
        // Given/When/Then: a misparse would mint a row with a fictional age; drop it instead.
        #expect(ProcessRow.seconds(fromElapsed: raw) == nil)
    }

    @Test("the descendant walk is transitive, so xcodebuild's grandchild collector is found")
    func descendantsAreTransitive() {
        // Given: the incident's tree — `simctl diagnose` is a GRANDchild, so `pgrep -P` would miss it.
        let rows = ProcessRow.parse(listing)

        // When: the walk starts at the xcodebuild pid.
        let descendants = ProcessRow.descendants(of: 65263, in: rows)

        // Then: both levels are there, and the clone's launchd_sim (parent 1) is not.
        #expect(descendants.map(\.pid).sorted() == [66815, 66819])
        #expect(!descendants.contains { $0.pid == 65855 })
    }

    @Test("a pid with no children yields nothing")
    func leafHasNoDescendants() {
        // Given/When/Then: the healthy case the watchdog sees on every scan that finds no collector.
        #expect(ProcessRow.descendants(of: 66819, in: ProcessRow.parse(listing)).isEmpty)
    }
}
