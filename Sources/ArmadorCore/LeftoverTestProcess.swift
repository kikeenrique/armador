//
//  LeftoverTestProcess.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A process `armador test-cleanup` ends, and the rule that selected it.
public struct LeftoverTestProcess: Equatable, Sendable {
    /// Why a process belongs to this checkout's test session.
    public enum Reason: Equatable, Sendable {
        /// An `xcodebuild`, `tuist` or `xcrun` whose arguments name this checkout's workspace.
        case namesWorkspace
        /// An executable inside this checkout's DerivedData build products: the app or a UI-test runner.
        case builtProduct

        /// The reason as the cleanup's output line says it.
        public var phrase: String {
            switch self {
            case .namesWorkspace:
                "names this checkout's workspace"
            case .builtProduct:
                "runs from this checkout's build products"
            }
        }
    }

    public let entry: ProcessTableEntry
    public let reason: Reason

    /// `<pid> <executable name> — <reason>`, the shortened form the output lines carry.
    public var summary: String {
        "\(entry.pid) \(entry.executableName) — \(reason.phrase)"
    }

    /// `entry`, selected for `reason`.
    public init(entry: ProcessTableEntry, reason: Reason) {
        self.entry = entry
        self.reason = reason
    }
}
