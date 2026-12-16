//
//  TestMatrixDocument+ScopedTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// § *Tests that don't run on every platform*: one row per test whose own guard narrows it below its
/// target's platforms (or per file when the guard covers all of it), and one per target whose kind
/// leaves a platform out, counting only the tests no guard narrows further. Each test is in one row,
/// which ticks its effective platforms: its target's destinations narrowed by its own guard. The class
/// and reason are the scoping comment's own (``PlatformScope``), so the page cannot drift from the
/// code. A guard that scopes no test is counted under the table, not listed.
extension TestMatrixDocument {
    /// One row of the scoped-tests table, before rendering.
    struct ScopedRow {
        let kind: TestKind
        let module: String
        let test: String
        let platforms: Set<Platform>
        let scope: PlatformScope?
        let path: String
        let line: Int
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
            let scope = [row.scope?.kind.rawValue ?? "?", Self.cell(row.scope?.why ?? "no Platform scope comment")]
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
            let scoped = scan.declarations.filter { narrowsTarget($0.platforms, kind: kind) }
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
                        platforms: effectivePlatforms(declaration.platforms, kind: kind),
                        scope: scope,
                        path: scan.path,
                        line: declaration.line
                    )
                }
            }
        }
        return rows
    }

    /// The rows a kind's destinations make: one per target of a kind that leaves a platform out.
    var targetRows: [ScopedRow] {
        TestKind.allCases.flatMap { kind -> [ScopedRow] in
            let app = Set(matrix.platforms)
            guard let manifest = matrix.manifests[kind], manifest.platforms.intersection(app) != app else {
                return []
            }
            let scope: PlatformScope? = if case let .scope(scope) = manifest.reading {
                scope
            } else {
                nil
            }
            return (matrix.modules[kind] ?? []).compactMap { module in
                let count = matrix.tests.count { test in
                    test.kind == kind && test.module == module && !narrowsTarget(test.declaration.platforms, kind: kind)
                }
                guard count > 0 else {
                    return nil
                }
                return ScopedRow(
                    kind: kind,
                    module: module,
                    test: "`\(module)\(kind.directory)` (\(Self.tests(count)))",
                    platforms: manifest.platforms,
                    scope: scope,
                    path: "",
                    line: 0
                )
            }
        }
    }

    /// `1 test`, `n tests`.
    static func tests(_ count: Int) -> String {
        count == 1 ? "1 test" : "\(count) tests"
    }

    /// The app's platforms a `kind` target builds for: all of them when its manifest could not be read.
    func targetPlatforms(of kind: TestKind) -> Set<Platform> {
        let app = Set(matrix.platforms)
        return matrix.manifests[kind].map { $0.platforms.intersection(app) } ?? app
    }

    /// The platforms a test whose guards compile it for `compiled` runs on: its target's, narrowed by
    /// its own guards.
    func effectivePlatforms(_ compiled: Set<Platform>, kind: TestKind) -> Set<Platform> {
        compiled.intersection(targetPlatforms(of: kind))
    }

    /// Whether a test's own guards leave out a platform its target builds for, so it needs a row of its
    /// own rather than its target's.
    func narrowsTarget(_ compiled: Set<Platform>, kind: TestKind) -> Bool {
        effectivePlatforms(compiled, kind: kind) != targetPlatforms(of: kind)
    }
}
