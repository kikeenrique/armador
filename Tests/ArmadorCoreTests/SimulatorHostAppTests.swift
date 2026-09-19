//
//  SimulatorHostAppTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("SimulatorHostApp")
struct SimulatorHostAppTests {
    /// An Xcode 26 developer directory: `Simulator.app` under `Contents/Developer/Applications`.
    private static let xcode26 = "/Applications/Xcode-26.6.app/Contents/Developer"
    /// An Xcode 27 developer directory: no `Simulator.app`, `DeviceHub.app` a level up.
    private static let xcode27 = "/Applications/Xcode-27.0.0.app/Contents/Developer"

    /// A file-exists probe that answers yes for exactly `present`.
    private static func probe(present: [String]) -> (String) -> Bool {
        { present.contains($0) }
    }

    @Test("an Xcode 26 layout resolves to Simulator.app inside that Xcode")
    func xcode26LayoutResolvesToSimulator() throws {
        // Given: only `Contents/Developer/Applications/Simulator.app` exists.
        let path = SimulatorHostApp.simulatorPath(developerDirectory: Self.xcode26)

        // When: the host GUI is resolved for that developer directory.
        let host = try SimulatorHostApp.resolve(developerDirectory: Self.xcode26,
                                                fileExists: Self.probe(present: [path]))

        // Then: it is Simulator.app, addressed by path and signalled as `Simulator`.
        #expect(host.kind == .simulator)
        #expect(host.applicationPath == "\(Self.xcode26)/Applications/Simulator.app")
        #expect(host.processName == "Simulator")
        #expect(host.displayName == "Simulator.app")
    }

    @Test("an Xcode 27 layout resolves to Device Hub, a sibling of Contents/Developer")
    func xcode27LayoutResolvesToDeviceHub() throws {
        // Given: Xcode 27 ships no Simulator.app — only `Contents/Applications/DeviceHub.app`.
        let path = SimulatorHostApp.deviceHubPath(developerDirectory: Self.xcode27)

        // When: the host GUI is resolved for that developer directory.
        let host = try SimulatorHostApp.resolve(developerDirectory: Self.xcode27,
                                                fileExists: Self.probe(present: [path]))

        // Then: Device Hub, one level ABOVE the developer directory.
        #expect(host.kind == .deviceHub)
        #expect(host.applicationPath == "/Applications/Xcode-27.0.0.app/Contents/Applications/DeviceHub.app")
        #expect(host.processName == "DeviceHub")
        #expect(host.displayName == "Device Hub")
    }

    @Test("Simulator.app wins when both exist, so a pinned Xcode 26 host behaves exactly as before")
    func simulatorWinsWhenBothExist() throws {
        // Given: a developer directory where both apps are present.
        let simulator = SimulatorHostApp.simulatorPath(developerDirectory: Self.xcode26)
        let deviceHub = SimulatorHostApp.deviceHubPath(developerDirectory: Self.xcode26)
        let both = [simulator, deviceHub]

        // When: the host GUI is resolved.
        let host = try SimulatorHostApp.resolve(developerDirectory: Self.xcode26,
                                                fileExists: Self.probe(present: both))

        // Then: the older app is preferred — CI still pins 26.6.
        #expect(host.kind == .simulator)
    }

    @Test("neither app present fails naming BOTH paths, the Xcode, and where the pin lives")
    func neitherAppPresent() {
        // Given: a developer directory with no host GUI at all (e.g. Command Line Tools selected).
        let developerDirectory = "/Library/Developer/CommandLineTools"

        // When: resolution is attempted. Then: it throws, and the message is actionable.
        #expect(throws: SimulatorHostAppError.self) {
            try SimulatorHostApp.resolve(developerDirectory: developerDirectory,
                                         fileExists: Self.probe(present: []))
        }
        let error = SimulatorHostAppError.noHostApp(
            developerDirectory: developerDirectory,
            simulatorPath: SimulatorHostApp.simulatorPath(developerDirectory: developerDirectory),
            deviceHubPath: SimulatorHostApp.deviceHubPath(developerDirectory: developerDirectory)
        )
        #expect(error.description.contains("Simulator.app"))
        #expect(error.description.contains("DeviceHub.app"))
        #expect(error.description.contains(developerDirectory))
        // And the ONE place the Xcode is pinned — never `xcode-select -s`, which would send the
        // reader to a machine-wide global that no longer decides anything here.
        #expect(error.description.contains("mise.toml [env] XCODE_VERSION"))
    }

    @Test("the app is opened BY PATH — a name lookup is what broke on an Xcode 27-only host")
    func opensByPath() throws {
        // Given: either generation's resolved host app.
        let simulatorPath = SimulatorHostApp.simulatorPath(developerDirectory: Self.xcode26)
        let deviceHubPath = SimulatorHostApp.deviceHubPath(developerDirectory: Self.xcode27)
        let simulator = try SimulatorHostApp.resolve(developerDirectory: Self.xcode26,
                                                     fileExists: Self.probe(present: [simulatorPath]))
        let deviceHub = try SimulatorHostApp.resolve(developerDirectory: Self.xcode27,
                                                     fileExists: Self.probe(present: [deviceHubPath]))
        let hosts = [simulator, deviceHub]

        // When/Then: `open` gets one absolute bundle path and never `-a <name>`.
        for host in hosts {
            #expect(host.openArguments == [host.applicationPath])
            #expect(!host.openArguments.contains("-a"))
            #expect(host.applicationPath.hasPrefix("/"))
        }
    }
}
