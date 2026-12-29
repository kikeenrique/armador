//
//  TestMatrixDocument+ScopedTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// § *Tests that don't run on every platform*: one row per test whose own guard narrows it below its
/// target's platforms (or per file when the guard covers all of it), and one per target that leaves a
/// platform out, counting only the tests no guard narrows further. Each test is in one row, which ticks
/// its effective platforms: its target's destinations narrowed by its own guard. The class and reason
/// are the scoping comment's own (``PlatformScope``), so the page cannot drift from the code; a target
/// whose platforms are not its kind's has no such comment, and its row says that. A guard that scopes no
/// test is counted under the table, not listed.
extension TestMatrixDocument {
    /// One row of the scoped-tests table, before rendering.
    struct ScopedRow {
        let kind: TestKind
        let module: String
        let test: String
        let platforms: Set<Platform>
        var scope: PlatformScope?
        let path: String
        let line: Int
        /// The class and reason printed when there is no `scope`.
        var unscoped = (kind: "?", why: "no Platform scope comment")
    }

    /// The scoped-tests table and its count line.
    var scopedTable: String {
        var lines = Self.header(["Kind", "Module", "Test"] + matrix.platforms.map(Self.name(of:)) + ["Class", "Why"])
        let sorted = (guardRows + targetRows).sorted { lhs, rhs in
            (TestKind.allCases.firstIndex(of: lhs.kind) ?? 0, lhs.module, lhs.path, lhs.line)
                < (TestKind.allCases.firstIndex(of: rhs.kind) ?? 0, rhs.module, rhs.path, rhs.line)
        }
        for row in sorted {
            let marks = matrix.platforms.map { Self.mark(row.platforms.contains($0)) }
            let scope = [row.scope?.kind.rawValue ?? row.unscoped.kind, Self.cell(row.scope?.why ?? row.unscoped.why)]
            lines.append(Self.row([row.kind.title, row.module, row.test] + marks + scope))
        }
        let guards = matrix.scans.flatMap(\.guards)
        let forks = guards.count { $0.role == .forksCode }
        let imports = guards.count { $0.role == .importOnly }
        lines.append("")
        lines.append("Not rows: \(forks) guards that fork code inside a test or a helper (every platform still runs "
            + "those tests) and \(imports) that wrap imports only.")
        return lines.joined(separator: "\n")
    }

    /// The rows a source guard makes: per test, or per file when the guard branch holds all its tests.
    var guardRows: [ScopedRow] {
        var rows: [ScopedRow] = []
        for scan in matrix.scans {
            guard let (kind, module) = TestMatrix.place(of: scan.path, modulesDirectory: matrix.modulesDirectory) else {
                continue
            }
            let suite = String(scan.path.split(separator: "/").last?.dropLast(".swift".count) ?? "")
            let scoped = scan.declarations.filter { narrowsTarget($0.platforms, kind: kind, module: module) }
            let groups = Dictionary(grouping: scoped) { "\($0.scopingGuardLine ?? 0)/\($0.scopingBranch ?? 0)" }
            for group in groups.values {
                guard let first = group.first else {
                    continue
                }
                let scope = first.scopingGuardLine.flatMap(scan.guardAt(line:))?.scope
                let wholeFile = group.count == scan.declarations.count && group.count > 1
                let members = wholeFile ? [first] : group
                rows += members.map { declaration in
                    ScopedRow(
                        kind: kind,
                        module: module,
                        test: wholeFile ? "`\(suite)` (\(Self.tests(group.count)))" : "`\(suite)/\(declaration.name)`",
                        platforms: declaration.platforms.intersection(matrix.platforms(of: kind, module: module)),
                        scope: scope,
                        path: scan.path,
                        line: declaration.line
                    )
                }
            }
        }
        return rows
    }

    /// The rows the targets' destinations make: one per target that leaves a platform out.
    var targetRows: [ScopedRow] {
        TestKind.allCases.flatMap { kind in
            (matrix.modules[kind] ?? []).compactMap { targetRow(kind: kind, module: $0) }
        }
    }

    /// `1 test`, `n tests`.
    static func tests(_ count: Int) -> String {
        count == 1 ? "1 test" : "\(count) tests"
    }

    /// The row of `module`'s target of `kind`; nil when it builds for every platform of the app, or when
    /// every test in it has a row of its own.
    private func targetRow(kind: TestKind, module: String) -> ScopedRow? {
        let app = Set(matrix.platforms)
        let platforms = matrix.platforms(of: kind, module: module)
        let count = matrix.tests.count { test in
            test.kind == kind && test.module == module
                && !narrowsTarget(test.declaration.platforms, kind: kind, module: module)
        }
        guard platforms != app, count > 0 else {
            return nil
        }
        var row = ScopedRow(
            kind: kind,
            module: module,
            test: "`\(module)\(kind.directory)` (\(Self.tests(count)))",
            platforms: platforms,
            scope: nil,
            path: "",
            line: 0
        )
        // The comment above the kind's destinations explains those destinations and no others.
        guard let manifest = matrix.manifests[kind], manifest.platforms.intersection(app) == platforms else {
            row.unscoped = (kind: "—", why: "the target's own destinations")
            return row
        }
        if case let .scope(scope) = manifest.reading {
            row.scope = scope
        }
        return row
    }

    /// Whether a test's own guards leave out a platform its target builds for, so it needs a row of its
    /// own rather than its target's.
    func narrowsTarget(_ compiled: Set<Platform>, kind: TestKind, module: String) -> Bool {
        !matrix.platforms(of: kind, module: module).isSubset(of: compiled)
    }
}
