//
//  SimulatorHostApp.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  WHICH GUI app hosts the simulators, for the Xcode that is actually selected. One injection point,
//  because Apple moved the app between Xcode generations and a name lookup cannot survive the move.
//
//  Two layouts, both of which must keep working: a host carries several Xcodes side by side, the branch
//  picks one, and while this branch pins 27.0 an older branch still pins a 26.x:
//
//  * Xcode ≤ 26 — `<Xcode>.app/Contents/Developer/Applications/Simulator.app`, bundle id
//    `com.apple.iphonesimulator`, process `Simulator`.
//  * Xcode 27 — `<Xcode>.app/Contents/Applications/DeviceHub.app`, bundle id `com.apple.dt.Devices`,
//    URL scheme `devices://`. Its `CFBundleExecutable` is `DevicesTrampoline`, but the process observed
//    running (2026-09-19) is `…/DeviceHub.app/Contents/MacOS/DeviceHub` — so `DeviceHub` is the name to
//    signal and to grep a `ps` listing for.
//
//  Apple's Xcode 27 release notes (§ Device Hub) and
//  `developer.apple.com/documentation/xcode/device-hub` state that "simulators run within Device Hub on
//  your Mac", that "when you run your app on a simulated device, Device Hub opens a compact window
//  showing your app on a device screen", and
//  `…/running-your-app-on-simulated-or-physical-devices` that "if you started a simulated device, the
//  device screen appears"; from the IDE it is *Xcode ▸ Open Developer Tool ▸ Device Hub*. Xcode 27 ships
//  NO `Simulator.app`, which is why `open -a Simulator` failed on a 27-only machine with *"Unable to find
//  application named 'Simulator'"*, taking `armador sim-prep visionos` — and therefore the whole visionOS
//  UI lane — down before a single test ran.
//
//  Resolution is by PATH under the PINNED developer directory (``DeveloperDirectory`` — `DEVELOPER_DIR`,
//  derived in `mise.toml` `[env]` from the branch's `XCODE_VERSION`), never by name: `open -a Simulator` is a
//  Launch Services name lookup over every installed app, so on a host with two Xcodes it can open the GUI
//  of the Xcode that is NOT selected, and on a 27-only host it finds nothing at all. Pure: the developer
//  directory and a file-exists probe come in, the decision comes out, so both generations are covered by
//  unit tests on either machine.
//

import Foundation

/// The GUI application that hosts the simulators for one Xcode installation.
public struct SimulatorHostApp: Sendable, Equatable {
    /// Which generation's app was found. See the type comment for the two layouts.
    public enum Kind: String, Sendable, Equatable {
        /// `Simulator.app` — Xcode 26 and earlier.
        case simulator
        /// `DeviceHub.app` — Xcode 27 and later.
        case deviceHub
    }

    /// Which app this is.
    public let kind: Kind

    /// Absolute path of the `.app` bundle, inside the selected Xcode.
    public let applicationPath: String

    /// The name to `killall` — and to look for in a `ps` listing. `DeviceHub`, not the bundle's
    /// `CFBundleExecutable` (`DevicesTrampoline`): the trampoline is what launches, the process that
    /// stays up is `DeviceHub`.
    public var processName: String {
        switch kind {
        case .simulator:
            "Simulator"
        case .deviceHub:
            "DeviceHub"
        }
    }

    /// What to hand `open`: the bundle PATH, never `-a <name>` — see the type comment.
    public var openArguments: [String] {
        [applicationPath]
    }

    /// How the app names itself in a log line, so a CI run states which GUI it opened.
    public var displayName: String {
        switch kind {
        case .simulator:
            "Simulator.app"
        case .deviceHub:
            "Device Hub"
        }
    }

    public init(kind: Kind, applicationPath: String) {
        self.kind = kind
        self.applicationPath = applicationPath
    }

    /// Where `Simulator.app` lives inside a developer directory (Xcode ≤ 26).
    public static func simulatorPath(developerDirectory: String) -> String {
        URL(fileURLWithPath: developerDirectory)
            .appendingPathComponent("Applications/Simulator.app")
            .path
    }

    /// Where `DeviceHub.app` lives, one level ABOVE the developer directory — it sits in
    /// `<Xcode>.app/Contents/Applications`, a sibling of `Contents/Developer` (Xcode 27+).
    public static func deviceHubPath(developerDirectory: String) -> String {
        URL(fileURLWithPath: developerDirectory)
            .deletingLastPathComponent()
            .appendingPathComponent("Applications/DeviceHub.app")
            .path
    }

    /// Resolve the simulator host GUI belonging to `developerDirectory` — the path a
    /// ``DeveloperDirectory`` resolved, NOT a fresh `xcode-select -p` read: the GUI must belong to
    /// the same Xcode as this run's `xcodebuild` and `simctl`.
    ///
    /// `Simulator.app` wins when both exist, so a host that still has Xcode 26 selected behaves exactly
    /// as it did before this type existed.
    ///
    /// - Parameters:
    ///   - developerDirectory: e.g. `/Applications/Xcode.app/Contents/Developer`.
    ///   - fileExists: probe for a path, injected so both layouts are testable on any machine.
    /// - Throws: ``SimulatorHostAppError/noHostApp(developerDirectory:simulatorPath:deviceHubPath:)``
    ///   when neither app is there.
    public static func resolve(developerDirectory: String,
                               fileExists: (String) -> Bool) throws -> SimulatorHostApp {
        let simulator = simulatorPath(developerDirectory: developerDirectory)
        if fileExists(simulator) {
            return SimulatorHostApp(kind: .simulator, applicationPath: simulator)
        }
        let deviceHub = deviceHubPath(developerDirectory: developerDirectory)
        if fileExists(deviceHub) {
            return SimulatorHostApp(kind: .deviceHub, applicationPath: deviceHub)
        }
        throw SimulatorHostAppError.noHostApp(developerDirectory: developerDirectory,
                                              simulatorPath: simulator,
                                              deviceHubPath: deviceHub)
    }

    /// Resolve against the real file system.
    public static func resolve(developerDirectory: String) throws -> SimulatorHostApp {
        try resolve(developerDirectory: developerDirectory) {
            FileManager.default.fileExists(atPath: $0)
        }
    }
}
