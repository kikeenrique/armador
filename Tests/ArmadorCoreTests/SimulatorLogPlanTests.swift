//
//  SimulatorLogPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("SimulatorLogPlan")
struct SimulatorLogPlanTests {
    /// Real `simctl list devices booted` output: runtime sections with nothing booted are still
    /// printed, so the parser must not attribute a device to the wrong section — or invent one.
    private static let bootedListing = """
    == Devices ==
    -- iOS 26.5 --
        iPhone 17 Pro (43E2F62C-0000-4000-8000-000000000000) (Booted)\u{20}
    -- watchOS 26.5 --
    -- visionOS 2.5 --
    -- visionOS 26.5 --
    """

    @Test("parses the booted device with its runtime section")
    func parsesBootedDevice() {
        // Given/When: the real listing, one device booted among empty sections, is parsed.
        let devices = SimulatorLogPlan.bootedDevices(inListOutput: Self.bootedListing)

        // Then: that one device, with its section's runtime.
        #expect(devices == [SimulatorLogPlan.BootedDevice(name: "iPhone 17 Pro",
                                                          udid: "43E2F62C-0000-4000-8000-000000000000",
                                                          runtime: "iOS 26.5")])
    }

    @Test("empty runtime sections contribute no devices")
    func ignoresEmptySections() {
        // Given: a listing of runtime sections with no device under any.
        let listing = """
        == Devices ==
        -- iOS 26.5 --
        -- visionOS 26.5 --
        """

        // When/Then: it parses to no device.
        #expect(SimulatorLogPlan.bootedDevices(inListOutput: listing).isEmpty)
    }

    /// A shut-down device is listed by `simctl list devices` (without `booted`) and must not be picked
    /// up if that broader output is ever passed in.
    @Test("only (Booted) lines count")
    func ignoresShutdownDevices() {
        // Given: one shut-down device and one booted device in the same section.
        let listing = """
        -- iOS 26.5 --
            iPhone 17 Pro (43E2F62C-0000-4000-8000-000000000000) (Shutdown)\u{20}
            iPad Pro 13-inch (M4) (11111111-2222-3333-4444-555555555555) (Booted)\u{20}
        """

        // When: it is parsed.
        let devices = SimulatorLogPlan.bootedDevices(inListOutput: listing)

        // Then: only the booted one.
        #expect(devices.count == 1)
        #expect(devices.first?.name == "iPad Pro 13-inch (M4)")
    }

    @Test("multiple booted devices are all reported, so the caller can disambiguate")
    func parsesMultipleBootedDevices() {
        // Given: a booted device in each of two runtime sections.
        let listing = """
        -- iOS 26.5 --
            iPhone 17 Pro (43E2F62C-0000-4000-8000-000000000000) (Booted)\u{20}
        -- visionOS 26.5 --
            Apple Vision Pro (99999999-8888-7777-6666-555555555555) (Booted)\u{20}
        """

        // When: it is parsed.
        let devices = SimulatorLogPlan.bootedDevices(inListOutput: listing)

        // Then: both, in listing order.
        #expect(devices.map(\.runtime) == ["iOS 26.5", "visionOS 26.5"])
    }

    @Test("process-only predicate")
    func processPredicate() {
        // Given/When/Then: a process and no subsystem give a process-only predicate.
        #expect(SimulatorLogPlan.predicate(process: "ExampleApp", subsystem: nil)
            == "process == \"ExampleApp\"")
    }

    @Test("subsystem narrows the predicate")
    func subsystemPredicate() {
        // Given/When/Then: a subsystem adds a CONTAINS clause.
        #expect(SimulatorLogPlan.predicate(process: "ExampleApp", subsystem: "FeatureSearch")
            == "process == \"ExampleApp\" AND subsystem CONTAINS \"FeatureSearch\"")
    }

    @Test("an empty subsystem is treated as absent, not as a match-nothing clause")
    func emptySubsystemPredicate() {
        // Given/When/Then: an empty subsystem gives the process-only predicate.
        #expect(SimulatorLogPlan.predicate(process: "ExampleApp", subsystem: "")
            == "process == \"ExampleApp\"")
    }

    /// `--info --debug` are load-bearing: the app's trace is almost entirely `Logger.debug`, which
    /// `log show` omits by default.
    @Test("log show arguments request debug + info levels")
    func logShowArgumentsIncludeDebugLevels() {
        // Given/When: the simulator argv for a 45-minute NDJSON capture.
        let arguments = SimulatorLogPlan.logShowArguments(udid: "UDID",
                                                          predicate: "process == \"ExampleApp\"",
                                                          since: "45m",
                                                          style: .ndjson)

        // Then: debug and info are requested, behind the spawn prefix, with the style and window.
        #expect(arguments.contains("--info"))
        #expect(arguments.contains("--debug"))
        #expect(arguments.prefix(5) == ["simctl", "spawn", "UDID", "log", "show"])
        #expect(arguments.contains("ndjson"))
        #expect(arguments.suffix(2) == ["--last", "45m"])
    }

    /// The macOS arm talks to the host's own `log` binary, so it must NOT carry the `simctl spawn`
    /// prefix — and must still request the levels the app actually logs at.
    @Test("host log show arguments drop the simctl prefix but keep every flag")
    func hostLogShowArguments() {
        // Given/When: the argv of a two-hour host capture.
        let arguments = SimulatorLogPlan.hostLogShowArguments(predicate: "process == \"ExampleApp\"",
                                                              since: "2h",
                                                              style: .ndjson)

        // Then: a plain `log show …` argv, debug + info requested, same style/window options.
        #expect(arguments.first == "show")
        #expect(!arguments.contains("simctl"))
        #expect(!arguments.contains("spawn"))
        #expect(arguments.contains("--info"))
        #expect(arguments.contains("--debug"))
        #expect(arguments.contains("ndjson"))
        #expect(arguments.suffix(2) == ["--last", "2h"])
    }

    /// The two arms must stay flag-identical: only the transport prefix may differ.
    @Test("the simulator arm is the host arm behind a simctl spawn prefix")
    func armsShareTheSameLogShowArguments() {
        // Given/When: both arms' argv for the same predicate, window and style.
        let host = SimulatorLogPlan.hostLogShowArguments(predicate: "P", since: "30m", style: .syslog)
        let simulator = SimulatorLogPlan.logShowArguments(udid: "UDID",
                                                          predicate: "P",
                                                          since: "30m",
                                                          style: .syslog)

        // Then: the simulator argv is exactly the host argv behind the spawn prefix.
        #expect(simulator == ["simctl", "spawn", "UDID", "log"] + host)
    }

    @Test("ndjson and syslog archives get distinguishable extensions")
    func archivePathExtension() {
        // Given/When/Then: NDJSON archives as `.ndjson`, syslog as `.txt`.
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .ndjson)
            == "tmp/sim-logs/20260822-131837.ndjson")
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .syslog)
            == "tmp/sim-logs/20260822-131837.txt")
    }

    /// Host captures land in a sibling folder, so a bare timestamped filename never loses which
    /// platform produced it.
    @Test("host captures archive under tmp/host-logs, simulator captures under tmp/sim-logs")
    func archivePathPerSource() {
        // Given/When/Then: each source archives under its own folder, whatever the style.
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .ndjson, source: .host)
            == "tmp/host-logs/20260822-131837.ndjson")
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .syslog, source: .host)
            == "tmp/host-logs/20260822-131837.txt")
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .ndjson, source: .simulator)
            == "tmp/sim-logs/20260822-131837.ndjson")
    }

    @Test("timestamp is the local-time capture instant")
    func timestampFormat() throws {
        // Given: a fixed instant, read in UTC.
        let date = Date(timeIntervalSince1970: 1_787_400_000)

        // When/Then: the timestamp is its `yyyyMMdd-HHmmss` spelling.
        #expect(try SimulatorLogPlan.timestamp(for: date, timeZone: #require(TimeZone(identifier: "UTC")))
            == "20260822-120000")
    }
}
