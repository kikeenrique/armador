//
//  AppLocatorTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

@Suite("AppLocator")
struct AppLocatorTests {
    private let context = AppContext(name: "Sample",
                                     schemeBundleIdentifiers: [
                                         "Sample": "com.example.sample",
                                         "FeatureSample3DExample": "com.example.3d"
                                     ])

    @Test("the settings query addresses the SAME container the build used (workspace, scheme, destination)")
    func buildSettingsArguments() throws {
        // Given: the invocation `armador run` builds with — the workspace is pinned on every platform.
        let invocation = BuildInvocation(
            scheme: "ExampleApp",
            destination: "platform=visionOS Simulator,name=Apple Vision Pro,OS=26.5",
            workspace: URL(fileURLWithPath: "/checkout/ExampleApp.xcworkspace")
        )

        // When: the locator composes the `-showBuildSettings` query from that same invocation.
        let arguments = AppLocator.showBuildSettingsArguments(for: invocation)
        let built = invocation.tuistArguments

        // Then: it names the container the build named, and the same scheme and destination.
        let queriedWorkspace = try #require(value(after: "-workspace", in: arguments))
        let builtWorkspace = try #require(value(after: "-workspace", in: built))
        #expect(queriedWorkspace == builtWorkspace,
                "the query must read the container the build wrote to, or it answers from stale DerivedData")
        #expect(value(after: "-scheme", in: arguments) == value(after: "-scheme", in: built))
        #expect(value(after: "-destination", in: arguments) == value(after: "-destination", in: built))

        // Then: never a `-project` query — that hashes to a different DerivedData container.
        #expect(!arguments.contains("-project"))
    }

    @Test("the settings query carries the build's configuration and typed settings, and no signing arguments")
    func buildSettingsArgumentsOfAVariant() {
        // Given: a variant build — its own configuration, a typed setting, provisioning updates.
        let invocation = BuildInvocation(scheme: "ExampleTool",
                                         destination: "platform=macOS,arch=arm64",
                                         workspace: URL(fileURLWithPath: "/checkout/ExampleApp.xcworkspace"),
                                         configuration: "Variant",
                                         provisioningTeamID: "<team_id>",
                                         buildSettings: ["EXAMPLE_FLAG=YES"])

        // When: the products query is composed from that invocation.
        let arguments = AppLocator.showBuildSettingsArguments(for: invocation)

        // Then: it reads the products folder that variant built into, and never reaches the account.
        #expect(arguments == [
            "-showBuildSettings",
            "-workspace", "/checkout/ExampleApp.xcworkspace",
            "-scheme", "ExampleTool",
            "-destination", "platform=macOS,arch=arm64",
            "-configuration", "Variant",
            "EXAMPLE_FLAG=YES"
        ])
        #expect(!arguments.contains("-allowProvisioningUpdates"))
    }

    @Test("each query names its own checkout's workspace, so two containers never cross")
    func buildSettingsArgumentsOverTwoContainers() {
        // Given: two worktrees, each with its own generated workspace and its own DerivedData.
        let destination = "platform=iOS Simulator,id=00000000-0000-0000-0000-000000000000"
        let first = BuildInvocation(scheme: "ExampleApp",
                                    destination: destination,
                                    workspace: URL(fileURLWithPath: "/checkouts/first/ExampleApp.xcworkspace"))
        let second = BuildInvocation(scheme: "ExampleApp",
                                     destination: destination,
                                     workspace: URL(fileURLWithPath: "/checkouts/second/ExampleApp.xcworkspace"))

        // When: each invocation composes its own settings query.
        let firstArguments = AppLocator.showBuildSettingsArguments(for: first)
        let secondArguments = AppLocator.showBuildSettingsArguments(for: second)

        // Then: each names its own root, and the two never resolve to the same container.
        #expect(value(after: "-workspace", in: firstArguments) == first.workspace.path)
        #expect(value(after: "-workspace", in: secondArguments) == second.workspace.path)
        #expect(value(after: "-workspace", in: firstArguments) != value(after: "-workspace", in: secondArguments))
    }

    @Test("extracts BUILT_PRODUCTS_DIR from -showBuildSettings output")
    func builtProductsDir() {
        // Given: settings output that names the directory twice, and output that names it not at all.
        let output = """
        Build settings for action build and target Application:
            ACTION = build
            BUILT_PRODUCTS_DIR = /DerivedData/ExampleApp/Build/Products/Debug-xrsimulator
            BUILT_PRODUCTS_DIR = /never/reached
        """
        // When/Then: the first value is taken, and none gives nil.
        #expect(AppLocator.builtProductsDir(fromBuildSettings: output)
            == "/DerivedData/ExampleApp/Build/Products/Debug-xrsimulator")
        #expect(AppLocator.builtProductsDir(fromBuildSettings: "no settings here") == nil)
    }

    @Test("bundle ids resolve from the app each scheme builds, as the gathered facts record it")
    func bundleResolution() throws {
        // Given: facts with the app's scheme and an example app's scheme.
        // When/Then: each scheme resolves to its own app's id.
        #expect(try AppLocator.bundleIdentifier(forScheme: "Sample",
                                                explicit: nil,
                                                context: context) == "com.example.sample")
        #expect(try AppLocator.bundleIdentifier(forScheme: "FeatureSample3DExample",
                                                explicit: nil,
                                                context: context) == "com.example.3d")
    }

    @Test("an explicit bundle id wins; a scheme that builds no app without one throws")
    func explicitAndUnknown() throws {
        // Given: the facts.
        // When/Then: an explicit id is returned as is; a scheme with no app id and no explicit one throws.
        #expect(try AppLocator.bundleIdentifier(forScheme: "Whatever",
                                                explicit: "com.explicit",
                                                context: context) == "com.explicit")
        #expect(throws: AppLocatorError.noBundleIdentifier(scheme: "Whatever")) {
            try AppLocator.bundleIdentifier(forScheme: "Whatever", explicit: nil, context: context)
        }
        #expect(AppLocatorError.noBundleIdentifier(scheme: "Whatever").description.contains("--bundle-id"))
    }

    /// The argument following `flag`, or nil when the flag is absent or trailing.
    private func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}
