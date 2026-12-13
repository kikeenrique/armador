//
//  TestBuildModeTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test`'s `--build-for-testing` / `--without-building` / `--test-products` options resolve to
//  one `TestBuildMode`, or to the message that rejects the combination before anything runs.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestBuildMode")
struct TestBuildModeTests {
    /// One invalid command line and the message it is refused with.
    struct InvalidCase: Sendable, CustomTestStringConvertible {
        let buildForTesting: Bool
        let withoutBuilding: Bool
        let testProducts: String?
        let message: String

        var testDescription: String {
            message
        }
    }

    private static let root = URL(fileURLWithPath: "/repo")

    static let invalidCases = [
        InvalidCase(buildForTesting: true,
                    withoutBuilding: true,
                    testProducts: "x.xctestproducts",
                    message: "--build-for-testing and --without-building exclude each other"),
        InvalidCase(buildForTesting: true,
                    withoutBuilding: false,
                    testProducts: nil,
                    message: "--build-for-testing needs --test-products <path>.xctestproducts"),
        InvalidCase(buildForTesting: false,
                    withoutBuilding: true,
                    testProducts: "",
                    message: "--without-building needs --test-products <path>.xctestproducts"),
        InvalidCase(buildForTesting: false,
                    withoutBuilding: false,
                    testProducts: "x.xctestproducts",
                    message: "--test-products needs --build-for-testing or --without-building")
    ]

    @Test("no split option resolves to build-and-test")
    func noOptionIsBuildAndTest() throws {
        // Given/When: a command line with none of the three options.
        let mode = try resolve().get()

        // Then: the plain `test` action, which builds and runs tests and names no bundle.
        #expect(mode == .buildAndTest)
        #expect(mode.action == "test")
        #expect(mode.builds && mode.runsTests)
        #expect(mode.testProducts == nil)
    }

    @Test("--build-for-testing with a relative path resolves against the repository root")
    func buildForTestingRelativePath() throws {
        // Given/When: `--build-for-testing --test-products build/Spike.xctestproducts`.
        let mode = try resolve(buildForTesting: true, testProducts: "build/Spike.xctestproducts").get()

        // Then: the build-only mode, with the bundle under the root and not the shell's directory.
        #expect(mode == .buildForTesting(products: URL(fileURLWithPath: "/repo/build/Spike.xctestproducts")))
        #expect(mode.action == "build-for-testing")
        #expect(mode.builds && !mode.runsTests)
    }

    @Test("--without-building with an absolute path keeps that path")
    func withoutBuildingAbsolutePath() throws {
        // Given/When: `--without-building --test-products /elsewhere/Spike.xctestproducts`.
        let mode = try resolve(withoutBuilding: true, testProducts: "/elsewhere/Spike.xctestproducts").get()

        // Then: the run-only mode, reading the given bundle, compiling nothing.
        #expect(mode == .testWithoutBuilding(products: URL(fileURLWithPath: "/elsewhere/Spike.xctestproducts")))
        #expect(mode.action == "test-without-building")
        #expect(!mode.builds && mode.runsTests)
        #expect(mode.summary == "test-without-building from /elsewhere/Spike.xctestproducts")
    }

    @Test("invalid combinations are rejected with a message naming the flags", arguments: invalidCases)
    func invalidCombinations(_ invalid: InvalidCase) {
        // Given/When: one invalid combination of the three options.
        let result = resolve(buildForTesting: invalid.buildForTesting,
                             withoutBuilding: invalid.withoutBuilding,
                             testProducts: invalid.testProducts)

        // Then: it fails, with the message `armador test` prints.
        #expect(result == .failure(TestBuildModeError(invalid.message)))
    }

    private func resolve(buildForTesting: Bool = false,
                         withoutBuilding: Bool = false,
                         testProducts: String? = nil) -> Result<TestBuildMode, TestBuildModeError> {
        TestBuildMode.resolve(buildForTesting: buildForTesting,
                              withoutBuilding: withoutBuilding,
                              testProducts: testProducts,
                              root: Self.root)
    }
}
