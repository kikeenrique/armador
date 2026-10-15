//
//  DocsCheckVerdict.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One module's `--check` verdict and the lines that report it. A module fails on either of two
//  things: a diagnostic of its own (``DocsCheckLog/moduleDiagnostics(in:module:)``), or a non-zero
//  xcodebuild exit with none. The second exists because a build that fails WITHOUT a diagnostic
//  under `Projects/<Module>/` — a missing scheme, a signing failure, an ambiguous container, a
//  dependency's documentation step — once printed "ok", so the check could pass while every module
//  aborted. The exit status is the authority; the log's errors and tail say why.
//

/// How one module's DocC check ended.
public enum DocsCheckVerdict: Equatable, Sendable {
    /// No diagnostic of the module's own, and xcodebuild exited 0.
    case clean
    /// The module's own diagnostics, repo-relative, sorted.
    case diagnostics([String])
    /// xcodebuild exited `status` with no diagnostic of the module's own; `errors` and `tail` are the
    /// log's error lines and its last lines.
    case buildFailed(status: Int32, errors: [String], tail: [String])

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
        }
    }

    /// The verdict on `module` from its docbuild's combined output and exit status.
    public init(module: String, log: String, exitStatus: Int32) {
        let own = DocsCheckLog.moduleDiagnostics(in: log, module: module)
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
