//
//  TestMatrixProblem.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Why `armador test-matrix` cannot measure the tree, or why a platform guard breaks the
/// platform-scope convention. Every case names the file (and line) to fix.
public enum TestMatrixProblem: Error, Equatable, CustomStringConvertible {
    /// A guard's condition cannot be evaluated.
    case condition(path: String, line: Int, error: PlatformConditionError)
    /// An `#elseif` / `#else` / `#endif` without its `#if`, or an `#if` never closed.
    case unbalancedGuard(path: String, line: Int)
    /// A guard keeps a test off a platform and the comment above it states no platform scope.
    case missingScope(path: String, line: Int, condition: String)
    /// The platform-scope comment above a guard is not in the convention's shape.
    case malformedScope(path: String, line: Int, text: String)
    /// A platform-scope comment sits above a guard that keeps no test off any platform.
    case strayScope(path: String, line: Int)
    /// A test kind's destinations exclude a platform and their declaration states no platform scope.
    case missingTargetScope(path: String, line: Int, kind: String)
    /// A test kind's destinations name platforms the default scheme's targets do not build for.
    case undeclaredDestination(path: String, line: Int, kind: String, platforms: [String])
    /// A manifest, test plan or pin file could not be read as expected.
    case unreadable(path: String, reason: String)

    /// One line naming the place and what to do.
    public var description: String {
        switch self {
        case let .condition(path, line, error):
            "\(path):\(line): \(error)"
        case let .unbalancedGuard(path, line):
            "\(path):\(line): unbalanced #if / #endif"
        case let .missingScope(path, line, condition):
            "\(path):\(line): `#if \(condition)` keeps a test off a platform but carries no "
                + "`// \(PlatformScope.marker) (<R1|R2|R3|Variant>): <why>` comment directly above it"
        case let .malformedScope(path, line, text):
            "\(path):\(line): the platform-scope comment is malformed — write "
                + "`// \(PlatformScope.marker) (<R1|R2|R3|Variant>): <why>` (read: \(text))"
        case let .strayScope(path, line):
            "\(path):\(line): a platform-scope comment above a guard that keeps no test off any platform — remove it"
        case let .missingTargetScope(path, line, kind):
            "\(path):\(line): the \(kind) targets' destinations leave out a platform but the declaration carries no "
                + "`// \(PlatformScope.marker) (<R1|R2|R3|Variant>): <why>` comment directly above it"
        case let .undeclaredDestination(path, line, kind, platforms):
            "\(path):\(line): the \(kind) targets' destinations name \(platforms.joined(separator: ", ")), which "
                + "the default scheme's targets leave out — add it to the app's targets or drop the destination"
        case let .unreadable(path, reason):
            "\(path): \(reason)"
        }
    }
}
