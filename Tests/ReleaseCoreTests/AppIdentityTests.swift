//
//  AppIdentityTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

/// The app's name and the names derived from it come from the environment, never from a literal.
@Suite("AppIdentity")
struct AppIdentityTests {
    @Test("APP_NAME names the app; unset or blank falls back to the placeholder")
    func name() {
        // Given/When/Then: a set name is taken trimmed, and no usable value gives the placeholder.
        #expect(AppIdentity.name(environment: ["APP_NAME": "Sample"]) == "Sample")
        #expect(AppIdentity.name(environment: ["APP_NAME": " Sample\n"]) == "Sample")
        #expect(AppIdentity.name(environment: ["APP_NAME": "  "]) == AppIdentity.placeholderName)
        #expect(AppIdentity.name(environment: [:]) == AppIdentity.placeholderName)
    }

    @Test("an environment is configured only when APP_NAME is set and not blank")
    func isConfigured() {
        // Given/When/Then: set, blank and missing.
        #expect(AppIdentity.isConfigured(environment: ["APP_NAME": "Sample"]))
        #expect(AppIdentity.isConfigured(environment: ["APP_NAME": AppIdentity.placeholderName]))
        #expect(!AppIdentity.isConfigured(environment: ["APP_NAME": " "]))
        #expect(!AppIdentity.isConfigured(environment: [:]))
    }

    @Test("the macOS test scheme is TEST_SCHEME_MACOS, else the app's workspace scheme")
    func macOSTestScheme() {
        // Given/When/Then: the explicit scheme wins; without it the workspace scheme follows the name.
        let explicit = ["APP_NAME": "Sample", "TEST_SCHEME_MACOS": "SampleKit"]
        #expect(AppIdentity.macOSTestScheme(environment: explicit) == "SampleKit")
        #expect(AppIdentity.macOSTestScheme(environment: ["APP_NAME": "Sample"]) == "Sample-Workspace")
        #expect(AppIdentity.macOSTestScheme(environment: ["TEST_SCHEME_MACOS": ""]) == "ExampleApp-Workspace")
    }

    @Test("the bundle identifier prefix is APP_BUNDLE_ID without its last component")
    func bundleIdentifierPrefix() {
        // Given/When/Then: a dotted identifier keeps everything up to its last dot; anything else
        // gives the placeholder prefix.
        #expect(AppIdentity.bundleIdentifierPrefix(environment: ["APP_BUNDLE_ID": "org.sample.App"]) == "org.sample.")
        #expect(AppIdentity.bundleIdentifierPrefix(environment: ["APP_BUNDLE_ID": "App"]) == "com.example.")
        #expect(AppIdentity.bundleIdentifierPrefix(environment: ["APP_BUNDLE_ID": ".App"]) == "com.example.")
        #expect(AppIdentity.bundleIdentifierPrefix(environment: [:]) == "com.example.")
    }

    @Test("in a process without APP_NAME every derived name carries the placeholder")
    func derivedNames() {
        // Given/When/Then: the package's own test run sets no APP_NAME.
        #expect(AppIdentity.workspaceName == "ExampleApp.xcworkspace")
        #expect(AppIdentity.projectName == "ExampleApp.xcodeproj")
        #expect(AppIdentity.workspaceScheme == "ExampleApp-Workspace")
        #expect(AppIdentity.testsScheme == "ExampleApp-Tests")
        #expect(AppIdentity.doccSettingPrefix == "EXAMPLEAPP_DOCC_")
    }
}
