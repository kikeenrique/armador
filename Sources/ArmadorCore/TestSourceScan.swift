//
//  TestSourceScan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The test declarations and platform guards of one Swift test source, for `armador test-matrix`.
///
/// What counts as a declaration is `reference/test-matrix.md` § *How the numbers are counted*. Each
/// `#if` branch admits the parent's platforms its condition admits and no earlier branch took
/// (``PlatformCondition``); a group that keeps a declared test off a platform its parent admits must
/// carry a ``PlatformScope`` comment, and one that scopes no test must not.
public struct TestSourceScan: Sendable {
    /// The file's path, as given.
    public let path: String
    /// Every test declaration, in file order.
    public let declarations: [TestDeclaration]
    /// Every `#if` group, in the order their `#endif` closes them.
    public let guards: [PlatformGuard]
    /// The text of every `@Suite(…)` attribute in the file; a tag named in one applies to every test
    /// in the file.
    public let suiteAttributes: [String]
    /// What is wrong with the file's guards; empty when nothing is.
    public let problems: [TestMatrixProblem]

    /// Scan `text`, the contents of the file at `path`, for an app that ships on `platforms`: code
    /// outside every guard compiles for those, so a guard narrows only when it leaves one of them out.
    public init(path: String, text: String, platforms: [Platform] = AppPlatforms.declared) {
        var scanner = TestSourceScanner(path: path,
                                        lines: text.split(separator: "\n", omittingEmptySubsequences: false),
                                        platforms: Set(platforms))
        scanner.run()
        self.path = path
        declarations = scanner.declarations
        guards = scanner.guards
        suiteAttributes = scanner.suiteAttributes
        problems = scanner.problems
    }

    /// The guard whose `#if` is on the one-based `line`, if any.
    public func guardAt(line: Int) -> PlatformGuard? {
        guards.first { $0.line == line }
    }
}
