//
//  XcodebuildCleanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The `--clean` step of `armador build` and `armador test`: what it cleans, and in which modes it runs
/// (`specs/build-and-commands.md` § Configuration, *Nor is a warning replayed*).
@Suite("XcodebuildClean")
struct XcodebuildCleanTests {
    private static let workspace = URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace")
    private static let products = URL(fileURLWithPath: "/repo/build/macos-test-products/Snapshot-macOS.xctestproducts")
    private static let expectedArguments = [
        "clean", "-workspace", "/repo/ExampleApp.xcworkspace", "-scheme", "ExampleApp-Workspace",
        "-destination", "platform=macOS,arch=arm64"
    ]

    @Test("the clean is Tuist's workspace scheme for the build's destination, never the test scheme")
    func cleansTheWorkspaceScheme() {
        // Given: the workspace and destination of a macOS build-for-testing run.
        let clean = XcodebuildClean(workspace: Self.workspace, destination: "platform=macOS,arch=arm64")

        // When/Then: its own xcodebuild line over every target of the workspace, for that platform —
        // not `ExampleApp-Tests`, whose build action is empty, so xcodebuild refuses to clean it.
        #expect(clean.arguments == Self.expectedArguments)
        #expect(!clean.arguments.contains("ExampleApp-Tests"))
        #expect(clean.summary.contains("ExampleApp-Workspace"))
    }

    @Test("with armador build --configuration, the clean names that configuration, whose products it removes")
    func cleansTheBuildsConfiguration() {
        // Given: a build of the Release configuration.
        let clean = XcodebuildClean(workspace: Self.workspace,
                                    destination: "platform=macOS,arch=arm64",
                                    configuration: "Release")

        // When/Then: the same line, then -configuration Release.
        #expect(clean.arguments == Self.expectedArguments + ["-configuration", "Release"])
    }

    @Test("test-without-building compiles nothing, so --clean is refused there")
    func withoutBuildingRefusesClean() {
        // Given: the mode that runs from a bundle.
        let running = TestBuildMode.testWithoutBuilding(products: Self.products)

        // When/Then: only the mode that compiles nothing refuses, with a message naming both flags.
        #expect(running.cleanRefusal?.contains("--without-building") == true)
        #expect(TestBuildMode.buildForTesting(products: Self.products).cleanRefusal == nil)
        #expect(TestBuildMode.buildAndTest.cleanRefusal == nil)
    }
}
