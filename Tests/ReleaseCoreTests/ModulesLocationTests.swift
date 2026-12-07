//
//  ModulesLocationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

/// `MODULES_DIR` names the folder holding the modules; unset keeps `Projects`, with today's paths.
@Suite("ModulesLocation")
struct ModulesLocationTests {
    @Test("an unset, blank or dot MODULES_DIR means Projects")
    func defaultDirectory() {
        // Given/When/Then: no usable value gives the default folder.
        #expect(ModulesLocation.directory(environment: [:]) == "Projects")
        #expect(ModulesLocation.directory(environment: ["MODULES_DIR": "  "]) == "Projects")
        #expect(ModulesLocation.directory(environment: ["MODULES_DIR": "."]) == "Projects")
        #expect(ModulesLocation.directory(environment: ["MODULES_DIR": "./"]) == "Projects")
    }

    @Test("MODULES_DIR is normalised to a relative folder without empty or dot components")
    func normalisedDirectory() {
        // Given/When/Then: slashes and dots around the folder are dropped; nested folders are kept.
        #expect(ModulesLocation.directory(environment: ["MODULES_DIR": "Modules"]) == "Modules")
        #expect(ModulesLocation.directory(environment: ["MODULES_DIR": " ./Modules/ "]) == "Modules")
        #expect(ModulesLocation.directory(environment: ["MODULES_DIR": "Sources//./Modules/"]) == "Sources/Modules")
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
        #expect(ModulesLocation.moduleRelativeComponents("Sources/Modules", modulesDirectory: "Sources/Modules") == [])
        #expect(ModulesLocation.moduleRelativeComponents("Projects/", modulesDirectory: "Projects") == [])
    }
}
