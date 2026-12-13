//
//  ModulesLocationTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

/// The gathered facts name the folder holding the modules; without them it is `Projects`, with today's
/// paths.
@Suite("ModulesLocation")
struct ModulesLocationTests {
    @Test("without gathered facts the modules folder is Projects")
    func defaultDirectory() {
        // Given: a test process, which installs no facts loader.
        // When / Then: the placeholder folder is used.
        #expect(ModulesLocation.directory == "Projects")
        #expect(ModulesLocation.defaultDirectory == "Projects")
    }

    @Test("a multi-component folder splits into its components")
    func multiComponentDirectory() {
        // Given/When/Then: each folder level is one component.
        #expect(ModulesLocation.components(of: "Sources/Modules") == ["Sources", "Modules"])
        #expect(ModulesLocation.components(of: "Projects") == ["Projects"])
    }

    @Test("a path under the modules folder gives the components after it")
    func pathUnderTheFolder() {
        // Given/When: paths under the default and a nested folder.
        let underDefault = ModulesLocation.moduleRelativeComponents("Projects/Feature/Tests/A.swift",
                                                                    modulesDirectory: "Projects")
        let underNested = ModulesLocation.moduleRelativeComponents("Sources/Modules/Feature/Sources/B.swift",
                                                                   modulesDirectory: "Sources/Modules")

        // Then: the module comes first, then the kind and the rest.
        #expect(underDefault == ["Feature", "Tests", "A.swift"])
        #expect(underNested == ["Feature", "Sources", "B.swift"])
    }

    @Test("a path outside the modules folder, or matching it only in part, gives nil")
    func pathNotUnderTheFolder() {
        // Given/When/Then: another folder, a partial prefix and a name that only starts alike are not under it.
        #expect(ModulesLocation.moduleRelativeComponents("Tuist/Project.swift", modulesDirectory: "Projects") == nil)
        #expect(ModulesLocation.moduleRelativeComponents("Sources/Feature/A.swift", modulesDirectory: "Sources/Modules")
            == nil)
        #expect(ModulesLocation.moduleRelativeComponents("ProjectsOld/Feature/A.swift", modulesDirectory: "Projects") == nil)
        #expect(ModulesLocation.moduleRelativeComponents("Projects/Feature", modulesDirectory: "Sources/Modules") == nil)
    }

    @Test("the modules folder itself gives no component")
    func exactFolder() {
        // Given/When/Then: the folder alone, with or without a trailing slash, is under itself with nothing after.
        #expect(ModulesLocation.moduleRelativeComponents("Sources/Modules", modulesDirectory: "Sources/Modules")?.isEmpty == true)
        #expect(ModulesLocation.moduleRelativeComponents("Projects/", modulesDirectory: "Projects")?.isEmpty == true)
    }
}
