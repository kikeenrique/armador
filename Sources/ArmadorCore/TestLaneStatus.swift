//
//  TestLaneStatus.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The one-word verdict `armador test`'s run summary opens with (TC-75). Taken from the SAME facts that
//  decide the exit code — the watchdog and the exit code itself — and never from xcsift's own `status`
//  field, which says `failed` for a retry-rescued run xcodebuild called green and `success` for a log
//  the watchdog cut short (measured on xcsift 1.5.0, see ``XcsiftTestReport``). A summary that could
//  disagree with the step's colour would be worse than none.
//

public enum TestLaneStatus: String, Sendable, Equatable {
    /// The run exited 0.
    case success
    /// The run exited non-zero for any reason but the watchdog: red tests (`65`), the 0-test tripwire
    /// (`3`), xcsift itself failing.
    case failed
    /// The inactivity watchdog stopped xcodebuild (exit `4`); the counts are whatever the partial log
    /// showed, not the lane's.
    case incomplete

    /// The heading form: `✓ success`, `❌ failed`, `⚠︎ incomplete`.
    public var heading: String {
        switch self {
        case .success:
            "✓ success"
        case .failed:
            "❌ failed"
        case .incomplete:
            "⚠︎ incomplete"
        }
    }

    /// The verdict for a finished `armador test` invocation.
    ///
    /// - Parameters:
    ///   - watchdogFired: whether the inactivity watchdog killed xcodebuild. Wins over everything.
    ///   - exitCode: the code the invocation is about to exit with; `nil` or `0` is success.
    public init(watchdogFired: Bool, exitCode: Int32?) {
        if watchdogFired {
            self = .incomplete
        } else if let exitCode, exitCode != 0 {
            self = .failed
        } else {
            self = .success
        }
    }
}
