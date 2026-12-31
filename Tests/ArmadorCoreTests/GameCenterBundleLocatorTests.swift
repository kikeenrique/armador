//
//  GameCenterBundleLocatorTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Finding the .gamekit bundle")
struct GameCenterBundleLocatorTests {
    @Test("only the bundles of the app's sources are found")
    func walk() throws {
        // Given: a repository with two bundles in its sources, copies where nothing is a source, and a file
        // with the extension.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let folders = [
            "Projects/App/Resources/Game.gamekit/en-GB", "Another.gamekit", "build/Copy.gamekit", ".build/Copy.gamekit",
            "Projects/App/Derived/Copy.gamekit", "tmp/Copy.gamekit", "Game.gamekit/Nested.gamekit"
        ]
        for folder in folders {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        try Data().write(to: root.appendingPathComponent("File.gamekit"))

        // When: it is walked.
        let found = GameCenterBundleLocator.bundles(under: root)

        // Then: the sources' alone, sorted, and nothing inside a bundle.
        #expect(found == ["Another.gamekit", "Game.gamekit", "Projects/App/Resources/Game.gamekit"])
    }

    @Test("one bundle is taken; none and several ask for --bundle, listing what was found")
    func single() throws {
        // Given/When/Then: one.
        #expect(try GameCenterBundleLocator.single(["Game.gamekit"]) == "Game.gamekit")

        // Then: none.
        let none = #expect(throws: GameCenterBundleLocatorError.self) { try GameCenterBundleLocator.single([]) }
        #expect(none?.description == "no .gamekit bundle found in the repository; name one with --bundle <path>")

        // Then: several.
        let several = #expect(throws: GameCenterBundleLocatorError.self) {
            try GameCenterBundleLocator.single(["A.gamekit", "B.gamekit"])
        }
        #expect(several?.description
            == "2 .gamekit bundles found; name one with --bundle <path>:\n  A.gamekit\n  B.gamekit")
    }
}
