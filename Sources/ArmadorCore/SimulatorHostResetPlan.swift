//
//  SimulatorHostResetPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The command sequence behind `armador sim-restart-core` (TC-34): restarting the HOST-side simulator
//  world, on the theory that it is where the RealityKit drawable-starvation state accumulates —
//  `simctl erase` clears the device image and demonstrably does NOT clear the stall (gotchas § "Orbit is
//  dead" … DRAWABLE STALL). The reset itself has never been measured to help either, and on 2026-09-20 the
//  documentary check that would have given it a case came back empty — the host retains only ~7 days of
//  `backboardd*.ips` reports and every dated TC-34 stall is from August — so it left every CI lane and
//  `mise/tasks/test-uitests`, and is now a HAND-RUN reset only. The plan stays because the command stays.
//  Pure and unit-testable: the order, the
//  graceful signals and the tolerate-failure flags are the whole contract, so they're asserted here rather
//  than only in a live run nobody can reproduce on CI.
//
//  Order matters. Shutting the devices down first means the service is torn down with no booted device
//  under it; killing the service first would leave orphaned `launchd_sim` worlds. Every step tolerates
//  failure so the command is idempotent and exits 0 with nothing running — "already stopped" is the
//  success case, not an error.
//
//  What this plan does NOT do is touch any GUI (2026-09-20). armador opens no simulator GUI — it boots
//  devices headless through `simctl` — so it has nothing of its own to close, and closing a human's open
//  window was never its business. The two `killall Simulator` / `killall DeviceHub` steps that used to sit
//  here are gone; `killall DeviceHub` was in any case measured on 2026-09-20 NOT to quit a running Device
//  Hub (the pid survived, the process name is exactly `DeviceHub`, and whether killall matched nothing or
//  Device Hub ignored the SIGTERM is unknown).
//
//  Nor can it fix a host `coreaudiod` wedge: that is a host daemon outside the simulator world entirely,
//  and no amount of shutting devices down or restarting CoreSimulatorService reaches it.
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
            // No GUI step follows, by decision (2026-09-20) — see the type comment. Nothing here signals
            // Simulator.app or Device Hub: armador opens neither, and a human's own window is not this
            // plan's to close.
            //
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
