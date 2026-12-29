//
//  TestMatrixDocument+RunsTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  § *What runs where*: per row and platform, the tests that run there out of the tests the row
//  declares. A test runs on a platform when its guards compile it there, its own target builds for it,
//  and its plan selects it; — marks a platform the row's targets do not build for at all.
//

import ReleaseCore

extension TestMatrixDocument {
    /// The runs-per-platform table.
    var runsTable: String {
        var lines = Self.header(["Tests (plan)"] + matrix.platforms.map(Self.name(of:)))
        for row in rows {
            let tests = matrix.tests.filter { $0.row == row }
            let built = tests.reduce(into: Set<Platform>()) { $0.formUnion(matrix.platforms(of: $1.kind, module: $1.module)) }
            lines.append(Self.row([title(of: row)] + matrix.platforms.map { platform in
                built.contains(platform) ? "\(tests.count { $0.runsOn.contains(platform) }) / \(tests.count)" : "—"
            }))
        }
        lines.append("")
        lines.append("Each cell is the tests that run on that platform / the tests the row declares; — = the row's "
            + "targets do not build for that platform. Which CI job runs each plan on each platform is the "
            + "app's CI configuration's to say, not this table's.")
        if let onRequestNote {
            lines += ["", onRequestNote]
        }
        return lines.joined(separator: "\n")
    }
}
