//
//  FixtureCopiesError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `armador test --fixture-copies` stops before anything is built.
public enum FixtureCopiesError: Error, Equatable, Sendable {
    /// `--fixture-copies-each` without `--fixture-copies`.
    case eachWithoutFolder
    /// `--fixture-copies-each` below 1.
    case eachBelowOne(Int)
    /// `--build-for-testing`, which runs no test.
    case buildOnly
    /// No folder at the path given.
    case noFolder(String)
    /// The folder holds no subfolder that is not a dot-folder.
    case noFixture(String)

    /// The stop line, without its `✗`.
    public var message: String {
        switch self {
        case .eachWithoutFolder:
            "--fixture-copies-each needs --fixture-copies <folder>"
        case let .eachBelowOne(value):
            "--fixture-copies-each must be 1 or more, not \(value)"
        case .buildOnly:
            "--fixture-copies needs a run that runs tests; --build-for-testing runs none"
        case let .noFolder(folder):
            "--fixture-copies: no folder at \(folder) (relative to the repository root)"
        case let .noFixture(folder):
            "--fixture-copies: \(folder) holds no fixture (its subfolders are the fixtures; dot-folders do not count)"
        }
    }
}
