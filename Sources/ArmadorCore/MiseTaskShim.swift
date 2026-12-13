//
//  MiseTaskShim.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What one `mise/tasks/<name>` file says about itself, and what it runs.
public struct MiseTaskShim: Equatable, Sendable {
    /// The task's name: its file name.
    public let name: String
    /// The `#MISE description=` header, without its quotes.
    public let description: String?
    /// The shebang's interpreter (`zsh`, `python3`), or `sh` with no shebang.
    public let interpreter: String
    /// Whether the body was read: only a shell script's is.
    public let scanned: Bool
    /// What the task runs or depends on — tasks, armador subcommands, scripts, tools — sorted and unique.
    public let invocations: [CommandGraphNode]

    /// A task as scanned.
    public init(name: String, description: String?, interpreter: String, scanned: Bool, invocations: [CommandGraphNode]) {
        self.name = name
        self.description = description
        self.interpreter = interpreter
        self.scanned = scanned
        self.invocations = invocations
    }
}
