//
//  GeneratedFactsError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `build/armador.json` cannot be used. Every case is a fault of the checkout, not of the command
/// line, and every message ends with the remedy: `mise run generate`.
public enum GeneratedFactsError: Error, Equatable, Sendable {
    /// The file does not exist.
    case missing(path: String)
    /// The file exists but is not a document this armador reads.
    case unreadable(path: String, reason: String)
    /// The file was gathered by another armador version.
    case otherVersion(path: String, gathered: String, running: String)
    /// A Tuist manifest, helper or package file, or a Swift package's `Package.swift` or
    /// `Package.resolved`, changed since the file was gathered (a change on the
    /// mise side alone is a note: ``GeneratedFactsFreshness/miseChanged``).
    case stale(path: String)

    /// The remedy every message ends with.
    public static let remedy = """
      Run `mise run generate` (it runs `tuist generate` for a Tuist app, then writes the file again).
    """

    /// The lines printed on stderr: the fault, then the remedy.
    public var lines: [String] {
        let fault = switch self {
        case let .missing(path):
            "✗ \(path) is missing: armador reads the app's schemes, targets and tasks from it."
        case let .unreadable(path, reason):
            "✗ \(path) cannot be read: \(reason)."
        case let .otherVersion(path, gathered, running):
            "✗ \(path) was gathered by armador \(gathered); this is armador \(running)."
        case let .stale(path):
            "✗ \(path) is stale: a manifest, helper or package file changed since it was gathered."
        }
        return [fault, Self.remedy]
    }
}
