//
//  ProcessAncestryEntry.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// One step up a process chain, read from `ps -o ppid=,comm= -p <pid>`: the parent's id and the process's
/// command. `sim-answer-microphone-prompt` logs its chain at start because macOS may attribute an
/// Accessibility check to the process that started the chain (a CI agent) rather than to armador, and the
/// log is how a CI run names the path a grant would need (TC-123).
public struct ProcessAncestryEntry: Equatable, Sendable {
    /// The parent process id.
    public let parentProcessIdentifier: Int32
    /// The command `ps` printed (on macOS, the executable's path).
    public let command: String

    public init(parentProcessIdentifier: Int32, command: String) {
        self.parentProcessIdentifier = parentProcessIdentifier
        self.command = command
    }

    /// Parse `ps -o ppid=,comm=` output: leading spaces, the parent id, spaces, the command (which may
    /// itself contain spaces). Nil for empty or malformed output (the process is gone).
    public init?(psOutput: String) {
        let line = psOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let space = line.firstIndex(where: \.isWhitespace),
              let parent = Int32(line[..<space]) else {
            return nil
        }
        let command = line[space...].trimmingCharacters(in: .whitespaces)
        guard !command.isEmpty else {
            return nil
        }
        self.init(parentProcessIdentifier: parent, command: command)
    }
}
