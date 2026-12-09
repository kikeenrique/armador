//
//  AppPlatformsTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("AppPlatforms")
struct AppPlatformsTests {
    @Test("unset or blank means every platform armador knows")
    func unsetOrBlank() throws {
        // Given: no value, an empty one and a blank one
        // When: each is parsed
        // Then: each gives every known platform, so an app that sets nothing keeps today's set
        #expect(try AppPlatforms.parse(nil) == Platform.allCases)
        #expect(try AppPlatforms.parse("") == Platform.allCases)
        #expect(try AppPlatforms.parse("  \t ") == Platform.allCases)
        #expect(try AppPlatforms.platforms(environment: [:]) == Platform.allCases)
    }

    @Test("the result follows Platform order whatever order the variable gives")
    func order() throws {
        // Given: platforms listed out of order
        // When: parsed
        // Then: they come back in Platform order
        #expect(try AppPlatforms.parse("visionos ios") == [.iOS, .visionOS])
        #expect(try AppPlatforms.parse("macos ios") == [.iOS, .macOS])
    }

    @Test("spaces, commas and both separate names")
    func separators() throws {
        // Given: the same two platforms separated by spaces, commas, and a mix
        // When/Then: each parses to the same list
        #expect(try AppPlatforms.parse("ios macos") == [.iOS, .macOS])
        #expect(try AppPlatforms.parse("ios,macos") == [.iOS, .macOS])
        #expect(try AppPlatforms.parse(" ios , macos ") == [.iOS, .macOS])
        #expect(try AppPlatforms.platforms(environment: ["APP_PLATFORMS": "macos"]) == [.macOS])
    }

    @Test("a platform named twice is listed once")
    func duplicates() throws {
        // Given/When/Then: duplicates collapse
        #expect(try AppPlatforms.parse("ios ios,ios macos") == [.iOS, .macOS])
    }

    @Test("an unknown name is an error naming the variable, the name and the accepted values")
    func unknown() {
        // Given: a list with a platform armador does not know
        // When: parsed
        // Then: it throws naming every unknown entry
        #expect(throws: AppPlatformsError.unknown(["tvos", "watchos"])) {
            try AppPlatforms.parse("ios tvos watchos")
        }
        let text = AppPlatformsError.unknown(["tvos"]).description
        #expect(text.contains("APP_PLATFORMS"))
        #expect(text.contains("'tvos'"))
        #expect(text.contains("ios macos visionos"))
        #expect(text.contains("mise.toml [env]"))
    }

    @Test("separators with no name are an error, not every platform")
    func emptyAfterParsing() {
        // Given: only separators
        // When: parsed
        // Then: it throws the empty error, which names the variable and the accepted values
        #expect(throws: AppPlatformsError.empty) {
            try AppPlatforms.parse(" , ,")
        }
        #expect(AppPlatforms.problem(environment: ["APP_PLATFORMS": ","]) == .empty)
        #expect(AppPlatforms.problem(environment: ["APP_PLATFORMS": "ios"]) == nil)
        #expect(AppPlatformsError.empty.description.contains("APP_PLATFORMS"))
        #expect(AppPlatformsError.empty.description.contains("ios macos visionos"))
    }

    @Test("the simulator platforms leave out macOS")
    func simulatorPlatforms() {
        // Given/When/Then: macOS runs on the host, so it needs no simulator
        #expect(AppPlatforms.simulatorPlatforms([.iOS, .macOS]) == [.iOS])
        #expect(AppPlatforms.simulatorPlatforms([.macOS]).isEmpty)
        #expect(AppPlatforms.simulatorPlatforms(Platform.allCases) == [.iOS, .visionOS])
    }

    @Test("the release default is the app's platforms")
    func releaseDefault() throws {
        // Given: an app on iOS and macOS
        // When: --platforms is absent
        // Then: the targets are the app's platforms
        #expect(try AppPlatforms.requested(nil, declared: [.iOS, .macOS]) == [.iOS, .macOS])
        #expect(try AppPlatforms.requested(nil, declared: Platform.allCases) == Platform.allCases)
        #expect(try AppPlatforms.requested("macos", declared: [.iOS, .macOS]) == [.macOS])
    }

    @Test("an explicit platform outside the app's set is refused naming APP_PLATFORMS")
    func refusesUndeclared() {
        // Given: an app on iOS and macOS
        // When: --platforms names visionOS
        // Then: it is refused with the platform and the variable named
        #expect(throws: AppPlatformsError.undeclared([.visionOS], declared: [.iOS, .macOS])) {
            try AppPlatforms.requested("ios,visionos", declared: [.iOS, .macOS])
        }
        let text = AppPlatformsError.undeclared([.visionOS], declared: [.iOS, .macOS]).description
        #expect(text.contains("visionos"))
        #expect(text.contains("APP_PLATFORMS = \"ios macos\""))
        // An unknown name still fails as before, before the app's set is consulted.
        #expect(throws: PlatformListError.self) {
            try AppPlatforms.requested("tvos", declared: [.iOS])
        }
    }
}
