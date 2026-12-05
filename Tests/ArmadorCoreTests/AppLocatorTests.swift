//
//  AppLocatorTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("AppLocator")
struct AppLocatorTests {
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

    @Test("bundle ids resolve from the scheme's mise [env] variable")
    func bundleResolution() throws {
        // Given: the app's bundle-id variable and one for another scheme, with no APP_NAME.
        let environment = ["APP_BUNDLE_ID": "com.example.app", "BUNDLE_ID_FeatureSample3DExample": "com.example.3d"]
        // When/Then: the placeholder app scheme and the other scheme each resolve to their own variable.
        #expect(try AppLocator.bundleIdentifier(forScheme: "ExampleApp",
                                                explicit: nil,
                                                environment: environment) == "com.example.app")
        #expect(try AppLocator.bundleIdentifier(forScheme: "FeatureSample3DExample",
                                                explicit: nil,
                                                environment: environment) == "com.example.3d")
    }

    @Test("the scheme named by APP_NAME is the one APP_BUNDLE_ID covers")
    func appSchemeFollowsAppName() throws {
        // Given: an environment that names the app.
        let environment = ["APP_NAME": "Sample", "APP_BUNDLE_ID": "com.example.sample"]
        // When/Then: the app's scheme resolves; the placeholder scheme is now just another scheme.
        #expect(try AppLocator.bundleIdentifier(forScheme: "Sample",
                                                explicit: nil,
                                                environment: environment) == "com.example.sample")
        #expect(throws: AppLocatorError.noBundleIdentifier(scheme: "ExampleApp")) {
            try AppLocator.bundleIdentifier(forScheme: "ExampleApp", explicit: nil, environment: environment)
        }
    }

    @Test("an explicit bundle id wins; an unknown scheme without one throws")
    func explicitAndUnknown() throws {
        // Given: an empty environment.
        // When/Then: an explicit id is returned as is; an unknown scheme with none throws.
        #expect(try AppLocator.bundleIdentifier(forScheme: "Whatever",
                                                explicit: "com.explicit",
                                                environment: [:]) == "com.explicit")
        #expect(throws: AppLocatorError.noBundleIdentifier(scheme: "Whatever")) {
            try AppLocator.bundleIdentifier(forScheme: "Whatever", explicit: nil, environment: [:])
        }
    }

    /// The argument following `flag`, or nil when the flag is absent or trailing.
    private func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}
