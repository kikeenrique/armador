//
//  GameCenterBundleError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Everything that keeps a Game Center resources file from being compared, found in one pass.
public struct GameCenterBundleError: Error, Equatable, CustomStringConvertible {
    /// One line per problem.
    public let problems: [String]

    public var description: String {
        problems.joined(separator: "\n")
    }

    public init(problems: [String]) {
        self.problems = problems
    }
}
