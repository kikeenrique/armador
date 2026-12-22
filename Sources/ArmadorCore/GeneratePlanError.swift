//
//  GeneratePlanError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why the flags typed to `armador generate` make no run (``GeneratePlan``).
public enum GeneratePlanError: Error, CustomStringConvertible, Equatable {
    /// `--gather-only` with a phase flag or a profile.
    case gatherOnlyWithPhase
    /// `--cache-profile` in a run that neither warms nor generates.
    case profileWithoutUse
    /// `--output` in a run that gathers no facts.
    case outputWithoutFacts

    /// The usage error's text.
    public var description: String {
        switch self {
        case .gatherOnlyWithPhase:
            "--gather-only runs neither install, warm nor generate; "
                + "give it without --install, --warm, --generate and --cache-profile"
        case .profileWithoutUse:
            "--cache-profile is read by the warm and the generate; add --warm or --generate, or leave it out"
        case .outputWithoutFacts:
            "--output names the facts file, and the facts are gathered only after a generate; "
                + "add --generate, or leave it out"
        }
    }
}
