//
//  GeneratedFactsError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `build/armador.json` cannot be used. Every case is a fault of the checkout, not of the command
/// line, or of the shell that runs a stale armador, and every message ends with a remedy:
/// `mise run generate`, or, for a file a newer armador gathered, reaching that armador.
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

    /// The remedy for a file that has to be gathered again.
    public static let remedy = """
      Run `mise run generate` (it runs `tuist generate` for a Tuist app, then writes the file again).
    """
    /// The remedy when the running armador is older than the one that gathered the file: gathering again
    /// from the same shell would run the same old armador.
    public static let staleShellRemedy = """
      A shell opened before the checkout's armador pin moved still runs the old one: open a new shell, or run \
    `mise x -- armador …`. Only if the checkout does pin this older armador, run `mise run generate`.
    """

    /// The lines printed on stderr: the fault, then the remedy.
    public var lines: [String] {
        let fault = switch self {
        case let .missing(path):
            "✗ \(path) is missing: armador reads the app's schemes, targets and tasks from it."
        case let .unreadable(path, reason):
            "✗ \(path) cannot be read: \(reason)."
        case let .otherVersion(path, gathered, running):
            Self.isOlder(running, than: gathered)
                ? "✗ \(path) was gathered by armador \(gathered); this is armador \(running), an older one."
                : "✗ \(path) was gathered by armador \(gathered); this is armador \(running)."
        case let .stale(path):
            "✗ \(path) is stale: a manifest, helper or package file changed since it was gathered."
        }
        if case let .otherVersion(_, gathered, running) = self, Self.isOlder(running, than: gathered) {
            return [fault, Self.staleShellRemedy]
        }
        return [fault, Self.remedy]
    }

    /// Whether `running` is a lower version than `gathered`, by their dotted numbers: a `-` or `+` suffix
    /// is left out, and a version that does not parse is never older.
    static func isOlder(_ running: String, than gathered: String) -> Bool {
        let core = { (version: String) in Semver(tag: String(version.prefix { $0 != "-" && $0 != "+" })) }
        guard let running = core(running), let gathered = core(gathered) else {
            return false
        }
        return running < gathered
    }
}
