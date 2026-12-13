//
//  TestMatrixDocument+ModulesTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  § *Tests per module*: the declared tests of each module, one column per row of the "what runs
//  where" table, so the columns add up to that table's declared counts.
//

extension TestMatrixDocument {
    /// The per-module counts table.
    var modulesTable: String {
        let columns = rows
        var lines = Self.header(["Module"] + columns.map(columnTitle))
        let modules = Array(Set(matrix.tests.map(\.module)).union(matrix.modules.values.flatMap(\.self))).sorted()
        for module in modules {
            lines.append(Self.row([module] + columns.map { row in
                let count = matrix.tests.count { $0.module == module && $0.row == row }
                switch row {
                case let .kind(kind):
                    return matrix.modules[kind]?.contains(module) == true ? "\(count)" : "—"
                case .taggedPlan:
                    return count == 0 ? "—" : "\(count)"
                }
            }))
        }
        lines.append(Self.row(["**Total**"] + columns.map { row in
            "**\(matrix.tests.count { $0.row == row })**"
        }))
        lines.append("")
        lines.append("A test counts once, however many cases it is parameterized over. — = the module has no "
            + "target of that kind (or no test the plan selects by tag); a tag-selected test is counted in its "
            + "plan's column, not its kind's.")
        return lines.joined(separator: "\n")
    }

    /// A column's heading: the kind, or the tag-selecting plan's name.
    func columnTitle(_ row: TestMatrix.Row) -> String {
        switch row {
        case let .kind(kind):
            kind.title
        case let .taggedPlan(name):
            name
        }
    }
}
