//
//  TestPartsFileError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why a parts file cannot be run (``TestPartsFile``).
public enum TestPartsFileError: Error, Equatable, Sendable {
    /// The file is not the JSON shape ``TestPartsFile`` decodes.
    case unreadable(path: String, reason: String)
    /// No group of that name; `known` lists the file's groups.
    case unknownGroup(String, known: [String])
    /// The file decodes but breaks a rule; one line per problem.
    case invalid([String])

    /// The message `armador test-parts` stops with.
    public var message: String {
        switch self {
        case let .unreadable(path, reason):
            "\(path): not a test-parts file — \(reason)"
        case let .unknownGroup(name, known):
            "no group named '\(name)' (the file has: \(known.joined(separator: ", ")))"
        case let .invalid(problems):
            "the parts file breaks its rules:\n" + problems.map { "  - \($0)" }.joined(separator: "\n")
        }
    }
}
