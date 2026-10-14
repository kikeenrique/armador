//
//  TestLaneStatus.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The one-word verdict `armador test`'s run summary opens with (TC-75). Taken from the SAME fact that
//  decides the exit code — the exit code itself — and never from xcsift's own `status` field, which says
//  `failed` for a retry-rescued run xcodebuild called green and `success` for a log that was cut short
//  (measured on xcsift 1.5.0, re-checked on 1.6.0, see ``XcsiftTestReport``). A summary that could
//  disagree with the step's colour would be worse than none.
//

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
