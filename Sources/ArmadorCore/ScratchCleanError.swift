//
//  ScratchCleanError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The two ways `armador clean-scratch` stops, with the exit codes the shell task had: a usage error
//  exits 2 and touches nothing; a refusal — a root that is not the project's, a scratch directory that
//  is a symbolic link, an entry that would land outside the scratch directories — exits 3, and is
//  raised before anything is deleted.
//

/// Why `clean-scratch` stopped.
public enum ScratchCleanError: Error, Equatable, Sendable {
    /// A bad argument; exit 2.
    case usage(String)
    /// A path the task will not touch; exit 3.
    case refused(String)

    /// The line printed on stderr, prefixed `clean-scratch:` as the shell task's were.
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
