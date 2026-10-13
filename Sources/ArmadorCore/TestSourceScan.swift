//
//  TestSourceScan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One test source file, read line by line for `armador test-matrix`: its test declarations, the
//  platforms each compiles for, and its `#if` groups. A declaration is a line starting `@Test`
//  followed by a non-letter (so `@Testing.Tag` is not one), or a line starting `func test` in a file
//  that imports XCTest — the counting rules of `reference/test-matrix.md` § *How the numbers are
//  counted*. Guards nest: each `#if` / `#elseif` / `#else` branch admits its parent's platforms that
//  its condition admits and no earlier branch took (``PlatformCondition``). A group that keeps a
//  declared test off a platform its parent admits must carry a ``PlatformScope`` comment; one that
//  does not scope a test must not. Pure — the text is the only input (``TestSourceScanner``).
//

/// The test declarations and platform guards of one Swift test source.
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

    /// Scan `text`, the contents of the file at `path`.
    public init(path: String, text: String) {
        var scanner = TestSourceScanner(path: path, lines: text.split(separator: "\n", omittingEmptySubsequences: false))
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
