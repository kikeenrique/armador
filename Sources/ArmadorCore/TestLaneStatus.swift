//
//  TestLaneStatus.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The one-word verdict `armador test`'s run summary opens with, taken from the exit code and never
/// from xcsift's `status`, which disagrees with it in both directions (`reference/gotchas.md`
/// § *xcsift's `status` is NOT the run's verdict…*). A summary that could disagree with the step's
/// colour would be worse than none.
public enum TestLaneStatus: String, Sendable, Equatable, Codable {
    /// The run exited 0.
    case success
    /// The run exited non-zero: red tests (`65`), the 0-test tripwire (`3`), xcsift itself failing.
    case failed

    /// The heading form: `✓ success`, `❌ failed`.
    public var heading: String {
        switch self {
        case .success:
            "✓ success"
        case .failed:
            "❌ failed"
        }
    }

    /// The verdict for a finished `armador test` invocation.
    ///
    /// - Parameter exitCode: the code the invocation is about to exit with; `nil` or `0` is success.
    public init(exitCode: Int32?) {
        if let exitCode, exitCode != 0 {
            self = .failed
        } else {
            self = .success
        }
    }
}
