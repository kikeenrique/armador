//
//  AppLocatorTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("AppLocator")
struct AppLocatorTests {
    @Test("queries the PROJECT container, never the workspace")
    func buildSettingsArguments() {
        let arguments = AppLocator.showBuildSettingsArguments(
            project: "ExampleApp.xcodeproj",
            scheme: "ExampleApp",
            destination: "platform=visionOS Simulator,name=Apple Vision Pro,OS=26.5"
        )
        #expect(arguments.contains("-project"))
        #expect(!arguments.contains("-workspace"))
    }

    @Test("extracts BUILT_PRODUCTS_DIR from -showBuildSettings output")
    func builtProductsDir() {
        let output = """
        Build settings for action build and target Application:
            ACTION = build
            BUILT_PRODUCTS_DIR = /DerivedData/ExampleApp/Build/Products/Debug-xrsimulator
            BUILT_PRODUCTS_DIR = /never/reached
        """
        #expect(AppLocator.builtProductsDir(fromBuildSettings: output)
            == "/DerivedData/ExampleApp/Build/Products/Debug-xrsimulator")
        #expect(AppLocator.builtProductsDir(fromBuildSettings: "no settings here") == nil)
    }

    @Test("bundle ids resolve from the scheme's mise [env] variable")
    func bundleResolution() throws {
        let environment = ["APP_BUNDLE_ID": "com.example.app", "EXAMPLE_3D_BUNDLE_ID": "com.example.3d"]
        #expect(try AppLocator.bundleIdentifier(forScheme: "ExampleApp",
                                                explicit: nil,
                                                environment: environment) == "com.example.app")
        #expect(try AppLocator.bundleIdentifier(forScheme: "FeatureSample3DExample",
                                                explicit: nil,
                                                environment: environment) == "com.example.3d")
    }

    @Test("an explicit bundle id wins; an unknown scheme without one throws")
    func explicitAndUnknown() throws {
        #expect(try AppLocator.bundleIdentifier(forScheme: "Whatever",
                                                explicit: "com.explicit",
                                                environment: [:]) == "com.explicit")
        #expect(throws: AppLocatorError.noBundleIdentifier(scheme: "Whatever")) {
            try AppLocator.bundleIdentifier(forScheme: "Whatever", explicit: nil, environment: [:])
        }
    }
}
