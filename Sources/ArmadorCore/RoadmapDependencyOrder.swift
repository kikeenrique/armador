//
//  RoadmapDependencyOrder.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The cross-feature order: "x depends_on d" puts d before x. Kahn's algorithm with the ready set
//  kept in code-point order, so the order is stable and independent of the file listing. Boards a
//  cycle keeps from ever becoming ready are named in `cycle` and appended, sorted, so they still show.
//  An unknown `depends_on` entry is not an edge (it is a warning elsewhere).
//

import Foundation

/// The topological order of a set of boards, and the slugs a dependency cycle left out of it.
public struct RoadmapDependencyOrder: Equatable, Sendable {
    /// Every slug, dependencies first; any cycle members come last, in code-point order.
    public let slugs: [String]
    /// The slugs no topological order could place, sorted; empty when there is no cycle.
    public let cycle: [String]
    /// Whether the order could not place every board.
    public let hasCycle: Bool

    public init(boards: [RoadmapBoard]) {
        let known = Set(boards.map(\.slug))
        var indegree: [String: Int] = [:]
        var dependents: [String: [String]] = [:]
        for board in boards {
            indegree[board.slug] = 0
            dependents[board.slug] = []
        }
        for board in boards {
            for dependency in board.dependsOn where known.contains(dependency) {
                indegree[board.slug, default: 0] += 1
                dependents[dependency, default: []].append(board.slug)
            }
        }
        var queue = indegree.filter { $0.value == 0 }.map(\.key).sorted(by: Self.precedes)
        var order: [String] = []
        while !queue.isEmpty {
            let slug = queue.removeFirst()
            order.append(slug)
            for dependent in dependents[slug] ?? [] {
                indegree[dependent, default: 0] -= 1
                if indegree[dependent] == 0 {
                    queue.append(dependent)
                }
            }
            queue.sort(by: Self.precedes)
        }
        let unplaced = known.subtracting(order).sorted(by: Self.precedes)
        let hasCycle = order.count != boards.count
        slugs = hasCycle ? order + unplaced : order
        cycle = hasCycle ? unplaced : []
        self.hasCycle = hasCycle
    }

    /// Code-point order — what a plain string sort means to every other tool that reads these files.
    public static func precedes(_ lhs: String, _ rhs: String) -> Bool {
        lhs.unicodeScalars.lexicographicallyPrecedes(rhs.unicodeScalars)
    }
}
