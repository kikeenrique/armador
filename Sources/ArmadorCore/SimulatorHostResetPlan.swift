//
//  SimulatorHostResetPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The command sequence behind `armador sim-restart-core`, the owner's hand-run reset of the host-side
/// simulator world (`specs/build-and-commands.md` § Tests).
///
/// Devices shut down before the service stops, because stopping the service first leaves orphaned
/// `launchd_sim` worlds. Every step tolerates failure, so the reset is idempotent and "already
/// stopped" is success. It touches no GUI, since armador opens none, and cannot reach a host
/// `coreaudiod` wedge.
public struct SimulatorHostResetPlan: Sendable {
    /// One external command in the sequence.
    public struct Step: Sendable, Equatable {
        public let executable: String
        public let arguments: [String]
        /// Whether a non-zero exit is expected and ignored (nothing to stop). True for every step here.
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

    /// Pause after the last step, giving `launchd_sim` and the service time to exit before the next
    /// `simctl` call respawns the service.
    public let settleSeconds: Double

    public var steps: [Step] {
        [
            Step(executable: "xcrun",
                 arguments: ["simctl", "shutdown", "all"],
                 tolerateFailure: true,
                 purpose: "shut every booted device down before the world under it goes away"),
            // SIGTERM, never `-9`: an abrupt kill of the service makes the next test-runner launch flaky,
            // while SIGTERM lets it unwind and respawn cleanly on the next `simctl` call.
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
