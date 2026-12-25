//
//  PlatformConditionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("PlatformCondition — the platforms a #if condition admits")
struct PlatformConditionTests {
    private static let all: Set<Platform> = [.iOS, .macOS, .visionOS, .watchOS, .tvOS]
    private static let cases: [(String, Set<Platform>)] = [
        ("os(iOS)", [.iOS]),
        ("os(iOS) || os(macOS)", [.iOS, .macOS]),
        ("os(iOS) || os(macOS) || os(visionOS) || os(watchOS) || os(tvOS)", all),
        ("canImport(UIKit)", [.iOS, .visionOS, .watchOS, .tvOS]),
        ("canImport(AppKit)", [.macOS]),
        ("DEBUG", all),
        ("!(os(iOS))", [.macOS, .visionOS, .watchOS, .tvOS]),
        ("(os(iOS) || os(macOS)) && canImport(UIKit)", [.iOS]),
        ("os(visionOS) // trailing comment", [.visionOS]),
        ("os(watchOS)", [.watchOS]),
        ("!os(watchOS)", [.iOS, .macOS, .visionOS, .tvOS]),
        ("canImport(WatchKit)", [.watchOS]),
        ("canImport(UIKit) && !os(watchOS)", [.iOS, .visionOS, .tvOS]),
        ("os(tvOS)", [.tvOS])
    ]

    @Test("conditions the test sources use evaluate to their platforms", arguments: cases)
    func evaluates(condition: String, expected: Set<Platform>) throws {
        // Given: a condition as written after `#if`.
        // When: it is evaluated.
        let platforms = try PlatformCondition(parsing: condition).platforms

        // Then: it admits exactly the expected platforms.
        #expect(platforms == expected, "`\(condition)`")
    }

    @Test("an unknown condition is an error, never a guess")
    func unknownConditionFails() {
        // Given: a condition naming a module the evaluator has no table entry for.
        // When/Then: evaluating it throws, naming the term.
        #expect(throws: PlatformConditionError.unknown("canImport(SomeKit)", condition: "canImport(SomeKit)")) {
            try PlatformCondition(parsing: "canImport(SomeKit)")
        }
    }

    @Test("a malformed condition is an error")
    func malformedConditionFails() {
        // Given/When/Then: an unbalanced parenthesis does not evaluate.
        #expect(throws: PlatformConditionError.self) {
            try PlatformCondition(parsing: "(os(iOS)")
        }
    }
}
