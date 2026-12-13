//
//  CommandsGraphError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why the commands graph could not be derived. Every case names the file to fix, because each one
/// means the graph would otherwise be silently incomplete.
public enum CommandsGraphError: Error, Equatable, CustomStringConvertible {
    /// An armador launch site whose executable (or `xcrun` tool) is not a literal the scanner can
    /// read, and that ``ArmadorLaunchDeclarations/nonLiteralSites`` does not declare.
    case unresolvedLaunch(file: String, expression: String)
    /// A ``ArmadorLaunchDeclarations/nonLiteralSites`` entry that matches no launch site any more, or
    /// a ``ArmadorLaunchDeclarations/launcherImplementations`` file that no longer starts a program.
    case staleDeclaration(String)
    /// A program started directly — `Process()` or swift-subprocess's `run` — in a file that is not a
    /// declared launcher implementation: a new way of running a program the scanner does not read.
    case undeclaredLauncher(file: String)
    /// A task runs `armador <subcommand>` and armador has no such subcommand.
    case unknownArmadorSubcommand(task: String, subcommand: String)
    /// A task runs or depends on a task that has no file in `mise/tasks/`.
    case unknownTask(task: String, reference: String)

    /// Whether this is a ``staleDeclaration(_:)``.
    public var isStaleDeclaration: Bool {
        if case .staleDeclaration = self {
            return true
        }
        return false
    }

    /// One line naming the file and what to do.
    public var description: String {
        switch self {
        case let .unresolvedLaunch(file, expression):
            "\(file): cannot read which program `\(expression)` runs — use a literal, or declare it in ArmadorLaunchDeclarations"
        case let .staleDeclaration(key):
            "ArmadorLaunchDeclarations: `\(key)` matches no launch site any more — remove it"
        case let .undeclaredLauncher(file):
            "\(file): starts a program the scanner does not read — launch through Shell, or declare the launcher"
        case let .unknownArmadorSubcommand(task, subcommand):
            "mise/tasks/\(task): runs `armador \(subcommand)`, which armador does not have"
        case let .unknownTask(task, reference):
            "mise/tasks/\(task): runs or depends on `\(reference)`, which has no file in mise/tasks/"
        }
    }
}
