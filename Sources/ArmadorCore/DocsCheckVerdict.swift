//
//  DocsCheckVerdict.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How one module's DocC check ended.
///
/// A module fails on a diagnostic of its own or on a non-zero xcodebuild exit with none, because a
/// build can fail with no diagnostic under `Projects/<Module>/` (a missing scheme, an ambiguous
/// container, a dependency's documentation step). The exit status is the authority; the log's
/// errors and tail say why.
public enum DocsCheckVerdict: Equatable, Sendable {
    /// No diagnostic of the module's own, and xcodebuild exited 0.
    case clean
    /// The module's own diagnostics, repo-relative, sorted.
    case diagnostics([String])
    /// xcodebuild exited `status` with no diagnostic of the module's own; `errors` and `tail` are the
    /// log's error lines and its last lines.
    case buildFailed(status: Int32, errors: [String], tail: [String])
    /// The nested package that holds the module did not build for the Mac: its `dump-symbol-graph`
    /// exited `status`. Only the package's `first` judged module carries the build's `lines`, so they are
    /// shown once for the whole package.
    case packageBuildFailed(status: Int32, lines: [String], first: Bool)

    /// Whether the module failed.
    public var failed: Bool {
        self != .clean
    }

    /// The lines under the status line, each indented four spaces.
    public var detailLines: [String] {
        switch self {
        case .clean:
            []
        case let .diagnostics(lines):
            lines.map { "    " + $0 }
        case let .buildFailed(_, errors, tail):
            (errors + tail).map { "    " + $0 }
        case let .packageBuildFailed(_, lines, first):
            first ? lines.map { "    " + $0 } : ["    (the package's build output is shown under its first module)"]
        }
    }

    /// The status line's result word.
    var result: String {
        switch self {
        case .clean:
            "ok"
        case .diagnostics:
            "FAILED"
        case let .buildFailed(status, _, _):
            "FAILED (xcodebuild exited \(status) with no module diagnostics)"
        case let .packageBuildFailed(status, _, _):
            "FAILED (its package does not build for the Mac: swift package dump-symbol-graph exited \(status))"
        }
    }

    /// The verdict on `module` from its docbuild's combined output and exit status.
    public init(module: String, log: String, exitStatus: Int32) {
        self.init(own: DocsCheckLog.moduleDiagnostics(in: log, module: module), log: log, exitStatus: exitStatus)
    }

    /// The verdict on the Swift package target whose folder is the repository-relative `folder`, from
    /// its docbuild's combined output and exit status.
    public init(folder: String, log: String, exitStatus: Int32) {
        self.init(own: DocsCheckLog.folderDiagnostics(in: log, folder: folder), log: log, exitStatus: exitStatus)
    }

    /// The verdict on a nested package's module from its `docc convert` output and exit status. DocC read
    /// only the module's catalog and its own symbol graphs (``DocsNestedDocc``), so every line it prints
    /// on a failure is the module's: they are all shown, blank lines dropped.
    public init(doccLog log: String, exitStatus: Int32) {
        guard exitStatus != 0 else {
            self = .clean
            return
        }
        let lines = DocsCheckLog.lines(of: log).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        self = .diagnostics(lines.isEmpty ? ["docc exited \(exitStatus) with no output"] : lines)
    }

    /// The verdict from the module's `own` diagnostics, the log they came from and the exit status.
    init(own: [String], log: String, exitStatus: Int32) {
        if !own.isEmpty {
            self = .diagnostics(own)
        } else if exitStatus != 0 {
            self = .buildFailed(status: exitStatus,
                                errors: DocsCheckLog.errorLines(in: log),
                                tail: DocsCheckLog.tail(of: log))
        } else {
            self = .clean
        }
    }

    /// The module's status line: its name padded to 30 columns after a two-space indent, then the result.
    public func statusLine(module: String) -> String {
        let padding = String(repeating: " ", count: max(0, 30 - module.count))
        return "  \(module)\(padding) \(result)"
    }
}
