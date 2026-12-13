//
//  AppIdentityTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// The app's name and the names derived from it come from the gathered facts, never from a literal.
@Suite("AppIdentity")
struct AppIdentityTests {
    @Test("without gathered facts the name and module are the placeholders")
    func placeholders() {
        // Given: a test process, which installs no facts loader.
        // When / Then: the placeholder name and the default module.
        #expect(AppIdentity.name == AppIdentity.placeholderName)
        #expect(AppIdentity.moduleName == "Application")
        #expect(AppIdentity.bundleIdentifier == nil)
    }

    @Test("the UI-test target is the app module's name followed by UITests")
    func uiTestsTarget() {
        // Given/When/Then: the default and a custom module.
        #expect(AppIdentity.uiTestsTarget(module: AppIdentity.defaultModuleName) == "ApplicationUITests")
        #expect(AppIdentity.uiTestsTarget(module: "AppMain") == "AppMainUITests")
    }

    @Test("the bundle identifier prefix is the default scheme's app id without its last component")
    func bundleIdentifierPrefix() {
        // Given/When/Then: a dotted identifier keeps everything up to its last dot; anything else
        // gives the placeholder prefix.
        #expect(AppIdentity.bundleIdentifierPrefix(of: "org.sample.App") == "org.sample.")
        #expect(AppIdentity.bundleIdentifierPrefix(of: "App") == "com.example.")
        #expect(AppIdentity.bundleIdentifierPrefix(of: ".App") == "com.example.")
        #expect(AppIdentity.bundleIdentifierPrefix(of: nil) == "com.example.")
        #expect(AppIdentity.bundleIdentifierPrefix == "com.example.")
    }

    @Test("in a process without gathered facts every derived name carries the placeholder")
    func derivedNames() {
        // Given/When/Then: the package's own test run loads no facts.
        #expect(AppIdentity.workspaceName == "ExampleApp.xcworkspace")
        #expect(AppIdentity.projectName == "ExampleApp.xcodeproj")
        #expect(AppIdentity.workspaceScheme == "ExampleApp-Workspace")
        #expect(AppIdentity.testsScheme == "ExampleApp-Tests")
        #expect(AppIdentity.doccSettingPrefix == "EXAMPLEAPP_DOCC_")
    }
}
