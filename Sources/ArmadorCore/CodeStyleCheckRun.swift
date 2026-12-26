//
//  CodeStyleCheckRun.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A finished `code-style-check`: the parts that ran and the ones that failed.
///
/// Every part runs whatever the ones before it gave, so one run reports everything there is to correct.
public struct CodeStyleCheckRun: Equatable, Sendable {
    /// The parts that ran, in order.
    public let parts: [CodeStyleCheckPart]
    /// The parts that failed, in order.
    public let failed: [CodeStyleCheckPart]

    /// 0 when every part passed, else 1.
    public var exitCode: Int32 {
        failed.isEmpty ? 0 : 1
    }

    /// Runs each of `parts` in order with `check`, which returns whether the part passed.
    public init(_ parts: [CodeStyleCheckPart], check: (CodeStyleCheckPart) async -> Bool) async {
        var failed: [CodeStyleCheckPart] = []
        for part in parts where await !check(part) {
            failed.append(part)
        }
        self.parts = parts
        self.failed = failed
    }

    /// The lines that end the run: one when everything passed, else a count and one line per failed part
    /// with its remedy. A run over typed paths says that it was no full check.
    public func closingLines(pathsTyped: Bool) -> [String] {
        let scope = pathsTyped ? " (the paths given only; the full check takes none)" : ""
        guard !failed.isEmpty else {
            return ["✓ code-style-check: \(parts.count) parts passed\(scope)"]
        }
        return ["✗ code-style-check: \(failed.count) of \(parts.count) parts failed\(scope):"]
            + failed.map { "  • \($0.rawValue) — \($0.remedy)" }
    }
}
