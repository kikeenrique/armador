//
//  TestDeclaration.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// One declared test, as `armador test-matrix` counts it: an `@Test` function, or a `func test…`
/// method in a file that imports XCTest. A parameterized test is still one declaration.
public struct TestDeclaration: Equatable, Sendable {
    /// The function's name.
    public let name: String
    /// The one-based line of the `@Test` attribute or the `func test…` line.
    public let line: Int
    /// The platforms the declaration compiles for, after every enclosing guard.
    public let platforms: Set<Platform>
    /// The `@Test(…)` attribute's text, all its lines joined (empty for an XCTest method); a tag
    /// named there applies to this test.
    public let attribute: String
    /// The one-based line of the innermost enclosing guard that keeps it off a platform, if any.
    public let scopingGuardLine: Int?
    /// Which branch of that guard holds it (0 for the `#if`, then each `#elseif` / `#else`).
    public let scopingBranch: Int?

    /// A declaration with every field given.
    public init(name: String,
                line: Int,
                platforms: Set<Platform>,
                attribute: String,
                scopingGuardLine: Int?,
                scopingBranch: Int?) {
        self.name = name
        self.line = line
        self.platforms = platforms
        self.attribute = attribute
        self.scopingGuardLine = scopingGuardLine
        self.scopingBranch = scopingBranch
    }
}
