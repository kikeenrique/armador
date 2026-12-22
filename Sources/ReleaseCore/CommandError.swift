//
//  CommandError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public struct CommandError: Error, CustomStringConvertible {
    public let executable: String
    public let arguments: [String]
    public let exitCode: Int32
    public let output: String
    /// The bound, in seconds, at which
    /// ``Shell/run(_:_:environment:echo:stream:mergeStandardError:input:inputLineFilter:timeout:)`` stopped
    /// the command — nil when the command exited by itself. Lets a caller tell "it hung past the deadline"
    /// from "it failed" (a boot wait that never finishes is reported as a timeout, with the device's state).
    public let timedOutAfter: TimeInterval?
    /// Whether the command failed by not reading all it was given: ``Shell/pipe(_:_:into:_:lineFilter:echo:)``'s
    /// second program, when it exited 0 but stopped reading before the first one's output ended.
    public let closedInputEarly: Bool

    /// The command as a log shows it — ``CommandEchoRedaction`` applied, like the `→` echo;
    /// ``arguments`` keeps what was run.
    public var shownCommand: String {
        CommandEchoRedaction.line(executable, arguments)
    }

    public var description: String {
        let command = "`\(shownCommand)`"
        if let timedOutAfter {
            return "\(command) was stopped after its \(Int(timedOutAfter.rounded())) s bound (exit \(exitCode))\n\(output)"
        }
        if closedInputEarly {
            return "\(command) closed its input before the end (exit \(exitCode))\n\(output)"
        }
        return "\(command) failed (exit \(exitCode))\n\(output)"
    }

    public init(executable: String,
                arguments: [String],
                exitCode: Int32,
                output: String,
                timedOutAfter: TimeInterval? = nil,
                closedInputEarly: Bool = false) {
        self.executable = executable
        self.arguments = arguments
        self.exitCode = exitCode
        self.output = output
        self.timedOutAfter = timedOutAfter
        self.closedInputEarly = closedInputEarly
    }
}
