//
//  GeneratePhase.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One `tuist` step of `armador generate`; the case order is the run order.
///
/// Install comes first because the warm and the generate read the packages it resolves. The generate
/// comes last because a warm leaves the workspace without the test scheme (`reference/gotchas.md` § *A
/// `tuist cache` warm leaves the workspace WITHOUT the test scheme*).
public enum GeneratePhase: String, CaseIterable, Sendable {
    /// `tuist install`: fetch the packages `Tuist/Package.swift` declares.
    case install
    /// `tuist cache warm`: store the binaries of the cache profile's targets.
    case warm
    /// `tuist generate --no-open`: write the workspace.
    case generate
}
