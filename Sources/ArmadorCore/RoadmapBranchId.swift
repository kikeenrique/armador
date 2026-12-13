//
//  RoadmapBranchId.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A branch id as `documentation/ways-of-working.md` § Branch names and task ids defines it: a kind
/// prefix, a dash and four digits (`TASK-0048`). It names an archive chunk of a rotated board.
public enum RoadmapBranchId {
    /// The kind prefixes a branch id may carry; `ADR` names a branch that executes an accepted ADR.
    public static let kinds: Set<String> = ["FEAT", "FIX", "TASK", "ADR"]

    /// Whether `id` is exactly `<KIND>-NNNN`; a dotted task counter (`TASK-0048.4`) is not a branch id.
    public static func isValid(_ id: String) -> Bool {
        let parts = id.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, kinds.contains(String(parts[0])) else {
            return false
        }
        let number = parts[1]
        return number.count == 4 && number.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// The id a branch name carries (`task/TASK-0048-source-comment-cleanup` → `TASK-0048`), or `nil`
    /// when the name does not follow the scheme.
    public static func find(inBranch branch: String) -> String? {
        let name = branch.split(separator: "/").last.map(String.init) ?? branch
        let parts = name.split(separator: "-", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count >= 2 else {
            return nil
        }
        let id = "\(parts[0])-\(parts[1])"
        return isValid(id) ? id : nil
    }
}
