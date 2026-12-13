//
//  AppModuleTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// Every name armador derives from the app's own module follows a gathered app module other than
/// `Application`.
@Suite("App module other than Application")
struct AppModuleTests {
    private static let module = "AppMain"

    @Test("the showcase flow runs in the app module's UI-test target")
    func showcaseFlow() {
        // Given/When/Then: the default keeps today's target; a custom module renames it.
        #expect(ShowcaseFlowInvocation.flow(module: "Application") == "ApplicationUITests/ShowcaseUITests")
        #expect(ShowcaseFlowInvocation.flow(module: Self.module) == "AppMainUITests/ShowcaseUITests")
    }

    @Test("the DocC check builds the app module through the app's scheme, and Application by its own name")
    func docsCheckScheme() {
        // Given/When/Then: the custom module takes the app's scheme; Application is then an ordinary module.
        #expect(DocsCheckInvocation.scheme(for: Self.module, appModule: Self.module) == "ExampleApp")
        #expect(DocsCheckInvocation.scheme(for: "Application", appModule: Self.module) == "Application")
    }

    @Test("the modules graph lands in the app module's catalog")
    func modulesGraphOutputDirectory() {
        // Given/When/Then: both the module folder and the catalog carry the module's name.
        #expect(ModulesGraphInvocation.outputDirectory(modulesDirectory: "Projects", appModule: Self.module)
            == "Projects/AppMain/Sources/AppMain.docc/Resources")
    }

    @Test("the showcase README names the flow folder inside the app module")
    func showcaseReadme() {
        // Given: a README for a run in a repository whose app module is not Application.
        let readme = ShowcaseReadme(capture: ShowcaseCapture(canvas: .iPadLandscape, date: "2026-11-02"),
                                    device: "iPad Pro 13-inch (M5), iOS 27.2",
                                    pose: nil,
                                    appearance: .light,
                                    native: false,
                                    screenshots: [],
                                    modulesDirectory: "Projects",
                                    appModule: Self.module)

        // When/Then: the flow's path goes through the module.
        #expect(readme.text.contains("(`Projects/AppMain/UITests/UserFlows/`)"))
    }
}
