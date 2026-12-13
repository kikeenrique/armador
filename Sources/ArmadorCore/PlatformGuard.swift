//
//  PlatformGuard.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One `#if … #endif` group of a test source, as `armador test-matrix` sees it.
public struct PlatformGuard: Equatable, Sendable {
    /// What the group does to the tests and code inside it.
    public enum Role: Equatable, Sendable {
        /// At least one branch keeps a declared test off a platform its parent admits: the group
        /// scopes tests, and must carry a ``PlatformScope`` comment.
        case scopesTests
        /// It narrows the platforms of code that is not a test declaration — a fork inside a test
        /// body or a helper; every platform still runs the tests.
        case forksCode
        /// Every branch that narrows holds only `import` lines.
        case importOnly
        /// No branch narrows (a `DEBUG` guard, or one listing every platform).
        case neutral
    }

    /// The one-based line of the `#if`.
    public let line: Int
    /// The `#if` condition's text.
    public let condition: String
    /// What the group does.
    public let role: Role
    /// How many test declarations it holds, in any branch, nested guards included.
    public let declarationCount: Int
    /// What the comment block above the `#if` says.
    public let reading: PlatformScope.Reading

    /// The scope its comment states, when it is well-formed.
    public var scope: PlatformScope? {
        if case let .scope(scope) = reading {
            return scope
        }
        return nil
    }

    /// A guard with every field given.
    public init(line: Int, condition: String, role: Role, declarationCount: Int, reading: PlatformScope.Reading) {
        self.line = line
        self.condition = condition
        self.role = role
        self.declarationCount = declarationCount
        self.reading = reading
    }
}
