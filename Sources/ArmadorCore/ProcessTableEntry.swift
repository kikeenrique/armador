//
//  ProcessTableEntry.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One row of `ps -axo pid=,ppid=,command=`: a process, its parent and its command line.
public struct ProcessTableEntry: Equatable, Sendable {
    /// The `ps` arguments whose output ``parse(_:)`` reads.
    public static let psArguments = ["-axo", "pid=,ppid=,command="]

    public let pid: Int32
    public let parentPID: Int32
    /// The command line as `ps` prints it: the executable, then its arguments, joined by spaces.
    public let command: String

    /// The command line's first word: the executable as it was launched (a path or a bare name). An
    /// executable path holding a space is cut at the space, since `ps` does not quote arguments.
    public var executable: String {
        String(command.split(separator: " ", maxSplits: 1).first ?? "")
    }

    /// The executable's last path component.
    public var executableName: String {
        String(executable.split(separator: "/").last ?? "")
    }

    /// An entry for `pid`, child of `parentPID`, running `command`.
    public init(pid: Int32, parentPID: Int32, command: String) {
        self.pid = pid
        self.parentPID = parentPID
        self.command = command
    }

    /// Every row of `output` that reads as `<pid> <ppid> <command>`; any other line is skipped.
    public static func parse(_ output: String) -> [ProcessTableEntry] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard fields.count == 3,
                  let pid = Int32(fields[0]),
                  let parentPID = Int32(fields[1]) else {
                return nil
            }
            let command = fields[2].trimmingCharacters(in: .whitespaces)
            guard !command.isEmpty else {
                return nil
            }
            return ProcessTableEntry(pid: pid, parentPID: parentPID, command: command)
        }
    }
}
