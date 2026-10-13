//
//  SimulatorLogPlanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
        let devices = SimulatorLogPlan.bootedDevices(inListOutput: Self.bootedListing)

        #expect(devices == [SimulatorLogPlan.BootedDevice(name: "iPhone 17 Pro",
                                                          udid: "43E2F62C-0000-4000-8000-000000000000",
                                                          runtime: "iOS 26.5")])
    }

    @Test("empty runtime sections contribute no devices")
    func ignoresEmptySections() {
        let listing = """
        == Devices ==
        -- iOS 26.5 --
        -- visionOS 26.5 --
        """

        #expect(SimulatorLogPlan.bootedDevices(inListOutput: listing).isEmpty)
    }

    /// A shut-down device is listed by `simctl list devices` (without `booted`) and must not be picked
    /// up if that broader output is ever passed in.
    @Test("only (Booted) lines count")
    func ignoresShutdownDevices() {
        let listing = """
        -- iOS 26.5 --
            iPhone 17 Pro (43E2F62C-0000-4000-8000-000000000000) (Shutdown)\u{20}
            iPad Pro 13-inch (M4) (11111111-2222-3333-4444-555555555555) (Booted)\u{20}
        """

        let devices = SimulatorLogPlan.bootedDevices(inListOutput: listing)

        #expect(devices.count == 1)
        #expect(devices.first?.name == "iPad Pro 13-inch (M4)")
    }

    @Test("multiple booted devices are all reported, so the caller can disambiguate")
    func parsesMultipleBootedDevices() {
        let listing = """
        -- iOS 26.5 --
            iPhone 17 Pro (43E2F62C-0000-4000-8000-000000000000) (Booted)\u{20}
        -- visionOS 26.5 --
            Apple Vision Pro (99999999-8888-7777-6666-555555555555) (Booted)\u{20}
        """

        let devices = SimulatorLogPlan.bootedDevices(inListOutput: listing)

        #expect(devices.map(\.runtime) == ["iOS 26.5", "visionOS 26.5"])
    }

    @Test("process-only predicate")
    func processPredicate() {
        #expect(SimulatorLogPlan.predicate(process: "ExampleApp", subsystem: nil)
            == "process == \"ExampleApp\"")
    }

    @Test("subsystem narrows the predicate")
    func subsystemPredicate() {
        #expect(SimulatorLogPlan.predicate(process: "ExampleApp", subsystem: "FeatureSearch")
            == "process == \"ExampleApp\" AND subsystem CONTAINS \"FeatureSearch\"")
    }

    @Test("an empty subsystem is treated as absent, not as a match-nothing clause")
    func emptySubsystemPredicate() {
        #expect(SimulatorLogPlan.predicate(process: "ExampleApp", subsystem: "")
            == "process == \"ExampleApp\"")
    }

    /// `--info --debug` are load-bearing: the app's trace is almost entirely `Logger.debug`, which
    /// `log show` omits by default.
    @Test("log show arguments request debug + info levels")
    func logShowArgumentsIncludeDebugLevels() {
        let arguments = SimulatorLogPlan.logShowArguments(udid: "UDID",
                                                          predicate: "process == \"ExampleApp\"",
                                                          since: "45m",
                                                          style: .ndjson)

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
        // Given a host capture request / When the argv is derived:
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
        // Given the same predicate/window/style / When both arms derive their argv:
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
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .ndjson)
            == "tmp/sim-logs/20260822-131837.ndjson")
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .syslog)
            == "tmp/sim-logs/20260822-131837.txt")
    }

    /// Host captures land in a sibling folder, so a bare timestamped filename never loses which
    /// platform produced it.
    @Test("host captures archive under tmp/host-logs, simulator captures under tmp/sim-logs")
    func archivePathPerSource() {
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .ndjson, source: .host)
            == "tmp/host-logs/20260822-131837.ndjson")
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .syslog, source: .host)
            == "tmp/host-logs/20260822-131837.txt")
        #expect(SimulatorLogPlan.archivePath(timestamp: "20260822-131837", style: .ndjson, source: .simulator)
            == "tmp/sim-logs/20260822-131837.ndjson")
    }

    @Test("timestamp is the local-time capture instant")
    func timestampFormat() throws {
        let date = Date(timeIntervalSince1970: 1_787_400_000)

        #expect(try SimulatorLogPlan.timestamp(for: date, timeZone: #require(TimeZone(identifier: "UTC")))
            == "20260822-120000")
    }
}
