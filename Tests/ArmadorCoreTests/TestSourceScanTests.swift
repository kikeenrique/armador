//
//  TestSourceScanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("TestSourceScan — declarations, guards and platform-scope comments")
struct TestSourceScanTests {
    private static let path = "Projects/Feature/Tests/FeatureTests.swift"

    @Test("a guarded test compiles only where its guard admits, and the guard's scope is read")
    func scopedTest() {
        // Given: one unguarded test and one under an iOS + macOS guard with a well-formed scope comment.
        let text = """
        import Testing

        struct FeatureTests {
            @Test("everywhere")
            func everywhere() {}

            // Some history that is not read.
            //
            // Platform scope (R1): the surface does not exist on visionOS,
            // so there is nothing to render.
            #if os(iOS) || os(macOS)
                @Test("flat only")
                func flatOnly() {}
            #endif
        }
        """

        // When: the file is scanned.
        let scan = TestSourceScan(path: Self.path, text: text)

        // Then: two declarations, the second on the flat platforms, and a guard that scopes it with the
        // comment's class and reason, joined onto one line.
        #expect(scan.problems.isEmpty, "\(scan.problems)")
        #expect(scan.declarations.map(\.name) == ["everywhere", "flatOnly"])
        #expect(scan.declarations.map(\.platforms) == [Set(AppPlatforms.declared), [.iOS, .macOS]])
        #expect(scan.declarations[1].scopingGuardLine == 11)
        #expect(scan.guardAt(line: 11)?.role == .scopesTests)
        #expect(scan.guardAt(line: 11)?.scope == PlatformScope(
            kind: .r1, why: "the surface does not exist on visionOS, so there is nothing to render."
        ))
    }

    @Test("a guard that scopes a test without a scope comment is a problem naming file and line")
    func missingScope() {
        // Given: a test under a guard with an ordinary comment above it.
        let text = """
        // iOS only, for a reason nobody stated in the convention.
        #if os(iOS)
            @Test func iOSOnly() {}
        #endif
        """

        // When: the file is scanned.
        let scan = TestSourceScan(path: Self.path, text: text)

        // Then: the problem names the file and the guard's line.
        #expect(scan.problems == [.missingScope(path: Self.path, line: 2, condition: "os(iOS)")])
        #expect(scan.problems.first?.description.hasPrefix("\(Self.path):2:") == true)
    }

    @Test("a fork inside a test body and an import-only guard are not scopes")
    func forksAreNotScopes() {
        // Given: an import guard and a test whose body forks per platform, neither commented.
        let text = """
        #if canImport(UIKit)
            import UIKit
        #else
            import AppKit
        #endif

        @Test func everywhere() {
            #if os(iOS)
                let value = 1
            #else
                let value = 2
            #endif
            #expect(value > 0)
        }
        """

        // When: the file is scanned.
        let scan = TestSourceScan(path: Self.path, text: text)

        // Then: nothing is wrong, the test runs everywhere, and the guards are classified as such.
        #expect(scan.problems.isEmpty, "\(scan.problems)")
        #expect(scan.declarations.first?.platforms == Set(AppPlatforms.declared))
        #expect(scan.guards.map(\.role).sorted { "\($0)" < "\($1)" } == [.forksCode, .importOnly])
    }

    @Test("a scope comment above a guard that scopes no test is stray")
    func strayScope() {
        // Given: a scope comment above a guard around a helper.
        let text = """
        // Platform scope (R1): not about a test at all.
        #if os(iOS)
            func helper() {}
        #endif
        """

        // When/Then: the scan reports it.
        #expect(TestSourceScan(path: Self.path, text: text).problems == [.strayScope(path: Self.path, line: 2)])
    }

    @Test("nested guards and #elseif / #else branches narrow from their parent")
    func nestedBranches() {
        // Given: a Variant group whose #else branch nests a macOS-only test.
        let text = """
        // Platform scope (Variant): each platform's own version.
        #if canImport(UIKit)
            @Test func uikitArm() {}
        #else
            @Test func appKitArm() {}
            // Platform scope (R2): only the Mac has it.
            #if DEBUG
                @Test func debugOnly() {}
            #endif
        #endif
        """

        // When: the file is scanned.
        let scan = TestSourceScan(path: Self.path, text: text)

        // Then: the arms split the platforms, DEBUG narrows nothing (and so carries a stray comment), and
        // the debug test's scoping guard is the Variant group's #else branch.
        #expect(scan.declarations.map(\.platforms) == [[.iOS, .visionOS], [.macOS], [.macOS]])
        #expect(scan.declarations.map(\.scopingBranch) == [0, 1, 1])
        #expect(scan.problems == [.strayScope(path: Self.path, line: 7)])
    }

    @Test("XCTest methods count only in a file importing XCTest; @Testing.Tag is not a test")
    func declarationRules() {
        // Given: an XCTest file with a test method and a helper, and a Swift Testing tag extension.
        let xctest = """
        import XCTest

        final class FlowUITests: XCTestCase {
            func testOpens() {}
            func disabled_slow() {}
        }
        """
        let tags = """
        extension Tag {
            @Testing.Tag static var slow: Self
        }
        func testLooksLikeOneButIsNot() {}
        """

        // When: both are scanned.
        // Then: only the XCTest method counts.
        #expect(TestSourceScan(path: Self.path, text: xctest).declarations.map(\.name) == ["testOpens"])
        #expect(TestSourceScan(path: Self.path, text: tags).declarations.isEmpty)
    }

    @Test("a malformed scope comment is reported")
    func malformedScope() {
        // Given: a scope comment with an unknown class.
        let text = """
        // Platform scope (R9): no such class.
        #if os(iOS)
            @Test func iOSOnly() {}
        #endif
        """

        // When: the file is scanned.
        let problems = TestSourceScan(path: Self.path, text: text).problems

        // Then: the problem is a malformed scope at the guard's line.
        guard case let .malformedScope(path, line, _) = problems.first else {
            Issue.record("expected a malformed scope, got \(problems)")
            return
        }
        #expect(path == Self.path && line == 2)
    }
}
