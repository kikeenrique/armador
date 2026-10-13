//
//  TestMatrixDocument+ScopedTable.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  § *Tests that don't run on every platform*: one row per test a platform guard scopes — or one per
//  file when the guard covers every test in it — and one per target whose kind's destinations leave
//  a platform out. The class and the reason are the guard's own `Platform scope` comment
//  (``PlatformScope``), so the page cannot drift from the code. A guard that forks code inside a test
//  body or a helper, or wraps imports only, scopes no test: every platform still runs the tests, so
//  it is counted under the table, not listed.
//

import ReleaseCore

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
        var lines = Self.header(["Kind", "Module", "Test"] + Platform.allCases.map(Self.name(of:)) + ["Class", "Why"])
        let sorted = (guardRows + targetRows).sorted { lhs, rhs in
            (TestKind.allCases.firstIndex(of: lhs.kind) ?? 0, lhs.module, lhs.path, lhs.line)
                < (TestKind.allCases.firstIndex(of: rhs.kind) ?? 0, rhs.module, rhs.path, rhs.line)
        }
        for row in sorted {
            let marks = Platform.allCases.map { Self.mark(row.platforms.contains($0)) }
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
            guard let (kind, module) = TestMatrix.place(of: scan.path) else {
                continue
            }
            let suite = String(scan.path.split(separator: "/").last?.dropLast(".swift".count) ?? "")
            let scoped = scan.declarations.filter { $0.platforms != PlatformCondition.all }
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
                        platforms: declaration.platforms,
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
            guard let manifest = matrix.manifests[kind], manifest.platforms != PlatformCondition.all else {
                return []
            }
            let scope: PlatformScope? = if case let .scope(scope) = manifest.reading {
                scope
            } else {
                nil
            }
            return (matrix.modules[kind] ?? []).map { module in
                let count = matrix.tests.count { $0.kind == kind && $0.module == module }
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
}
