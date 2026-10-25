//
//  ScratchCleanError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// Why `clean-scratch` stopped. Both are raised before anything is deleted.
public enum ScratchCleanError: Error, Equatable, Sendable {
    /// A bad argument; exit 2.
    case usage(String)
    /// A path the task will not touch; exit 3.
    case refused(String)

    /// The line printed on stderr, prefixed `clean-scratch:`.
    public var message: String {
        switch self {
        case let .usage(text),
             let .refused(text):
            "clean-scratch: \(text)"
        }
    }

    /// The process exit code.
    public var exitCode: Int32 {
        switch self {
        case .usage:
            2
        case .refused:
            3
        }
    }
}
