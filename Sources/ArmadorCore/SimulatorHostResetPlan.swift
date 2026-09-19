//
//  SimulatorHostResetPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The command sequence behind `armador sim-restart-core` (TC-34): restarting the HOST-side simulator
//  world, which is where the RealityKit drawable-starvation state accumulates — `simctl erase` clears the
//  device image and does NOT clear it (gotchas § "Orbit is dead" … DRAWABLE STALL). Pure and
//  unit-testable: the order, the graceful signals and the tolerate-failure flags are the whole contract,
//  so they're asserted here rather than only in a live run nobody can reproduce on CI.
//
//  Order matters. Shutting the devices down first means the host GUI and the service are torn down with
//  no booted device under them; killing the service first would leave orphaned `launchd_sim` worlds. Every
//  step tolerates failure so the command is idempotent and exits 0 with nothing running — "already stopped"
//  is the success case, not an error.
//
//  armador itself opens NO simulator GUI (2026-09-19) — it boots devices headless through `simctl`. The GUI
//  steps stay anyway: a developer's own open Simulator.app or Device Hub still holds the render server, and
//  tearing the host world down is this plan's whole job.
//

public struct SimulatorHostResetPlan: Sendable {
    /// One external command in the sequence.
    public struct Step: Sendable, Equatable {
        public let executable: String
        public let arguments: [String]
        /// Whether a non-zero exit is expected and ignored (nothing to stop). True for every step here —
        /// see the type comment.
        public let tolerateFailure: Bool
        /// Why the step exists, printed as it runs so a CI log explains itself.
        public let purpose: String

        public init(executable: String, arguments: [String], tolerateFailure: Bool, purpose: String) {
            self.executable = executable
            self.arguments = arguments
            self.tolerateFailure = tolerateFailure
            self.purpose = purpose
        }
    }

    /// Pause after the last step, giving `launchd_sim`/the service time to finish exiting before the next
    /// `simctl` call respawns the service. Not a fix for anything measured — insurance against tearing the
    /// world down and re-entering it in the same instant.
    public let settleSeconds: Double

    public var steps: [Step] {
        [
            Step(executable: "xcrun",
                 arguments: ["simctl", "shutdown", "all"],
                 tolerateFailure: true,
                 purpose: "shut every booted device down before the world under it goes away"),
            // `killall` (SIGTERM), not `osascript -e 'quit app "Simulator"'`: AppleScript's `quit app`
            // LAUNCHES a non-running app before quitting it, and the `System Events`-guarded variant needs
            // an Automation (TCC) grant no CI VM can answer. SIGTERM is a Cocoa app's ordinary quit path.
            Step(executable: "killall",
                 arguments: ["Simulator"],
                 tolerateFailure: true,
                 purpose: "quit the Simulator GUI (holds the render server); exits 1 when not running"),
            // Both generations of the GUI are signalled unconditionally — Simulator.app up to Xcode 26,
            // Device Hub from 27 — rather than resolving the selected Xcode's one: this plan is PURE,
            // only one of the two can be running on any host, and "no matching processes" is already the
            // success case. `DeviceHub` — not `DevicesTrampoline`, the bundle's CFBundleExecutable: the
            // trampoline launches, the process that stays up and holds the render server is `DeviceHub`.
            Step(executable: "killall",
                 arguments: ["DeviceHub"],
                 tolerateFailure: true,
                 purpose: "quit the Device Hub GUI (Xcode 27's simulator host); exits 1 when not running"),
            // Deliberately NOT `-9`. An abrupt kill of the service produced a runner-launch flake on the
            // very next run (TC-34); SIGTERM lets it unwind and respawn cleanly on the next `simctl` call.
            Step(executable: "killall",
                 arguments: ["com.apple.CoreSimulator.CoreSimulatorService"],
                 tolerateFailure: true,
                 purpose: "terminate CoreSimulatorService — the host graphics state lives here; respawns on demand")
        ]
    }

    public init(settleSeconds: Double = 3) {
        self.settleSeconds = settleSeconds
    }
}
