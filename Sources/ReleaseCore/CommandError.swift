//
//  CommandError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public struct CommandError: Error, CustomStringConvertible {
    public let executable: String
    public let arguments: [String]
    public let exitCode: Int32
    public let output: String
    /// The bound, in seconds, at which ``Shell/run(_:_:environment:echo:stream:mergeStandardError:input:timeout:)``
    /// stopped the command — nil when the command exited by itself. Lets a caller tell "it hung past
    /// the deadline" from "it failed" without reading the exit status (TC-114: a boot wait that never
    /// finishes must be reported as a timeout, with the device's state).
    public let timedOutAfter: TimeInterval?

    public var description: String {
        let command = "`\(executable) \(arguments.joined(separator: " "))`"
        if let timedOutAfter {
            return "\(command) was stopped after its \(Int(timedOutAfter.rounded())) s bound (exit \(exitCode))\n\(output)"
        }
        return "\(command) failed (exit \(exitCode))\n\(output)"
    }

    public init(executable: String,
                arguments: [String],
                exitCode: Int32,
                output: String,
                timedOutAfter: TimeInterval? = nil) {
        self.executable = executable
        self.arguments = arguments
        self.exitCode = exitCode
        self.output = output
        self.timedOutAfter = timedOutAfter
    }
}
