//
//  AppPlatformsTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("AppPlatforms")
struct AppPlatformsTests {
    private let context = AppContext(name: "Sample",
                                     schemePlatforms: ["Sample": [.iOS, .macOS], "SampleWatch": []])

    @Test("without gathered facts the default scheme builds for every platform armador knows")
    func placeholder() {
        // Given: a test process, which installs no facts loader.
        // When / Then: the placeholder's scheme covers every platform.
        #expect(AppPlatforms.declared == Platform.allCases)
        #expect(AppContext.placeholder.platforms == Platform.allCases)
    }

    @Test("a scheme's platforms come from the facts; an unknown scheme is an error naming it")
    func schemePlatforms() throws {
        // Given: facts with an app scheme and a scheme armador builds for no platform of.
        // When / Then: each scheme's list, and the error for a name the facts lack.
        #expect(try AppPlatforms.platforms(ofScheme: "Sample", in: context) == [.iOS, .macOS])
        #expect(try AppPlatforms.platforms(ofScheme: "SampleWatch", in: context).isEmpty)
        #expect(throws: AppPlatformsError.unknownScheme("Missing")) {
            try AppPlatforms.platforms(ofScheme: "Missing", in: context)
        }
        #expect(AppPlatformsError.unknownScheme("Missing").description.contains("mise run generate"))
    }

    @Test("the simulator platforms leave out macOS")
    func simulatorPlatforms() {
        // Given/When/Then: macOS runs on the host, so it needs no simulator
        #expect(AppPlatforms.simulatorPlatforms([.iOS, .macOS]) == [.iOS])
        #expect(AppPlatforms.simulatorPlatforms([.macOS]).isEmpty)
        #expect(AppPlatforms.simulatorPlatforms(Platform.allCases) == [.iOS, .visionOS])
    }

    @Test("the release default is the scheme's platforms")
    func releaseDefault() throws {
        // Given: a scheme on iOS and macOS
        // When: --platforms is absent
        // Then: the targets are the scheme's platforms
        #expect(try AppPlatforms.requested(nil, scheme: "Sample", declared: [.iOS, .macOS]) == [.iOS, .macOS])
        #expect(try AppPlatforms.requested(nil, declared: Platform.allCases) == Platform.allCases)
        #expect(try AppPlatforms.requested("macos", scheme: "Sample", declared: [.iOS, .macOS]) == [.macOS])
    }

    @Test("a platform outside the scheme's is refused naming the scheme, its platforms and the way out")
    func refusesUndeclared() {
        // Given: a scheme on iOS and macOS
        // When: visionOS is asked for
        // Then: it is refused with the platform, the scheme and its platforms named
        let expected = AppPlatformsError.undeclared([.visionOS], scheme: "Sample", declared: [.iOS, .macOS])
        #expect(throws: expected) {
            try AppPlatforms.requested("ios,visionos", scheme: "Sample", declared: [.iOS, .macOS])
        }
        #expect(throws: expected) {
            try AppPlatforms.require([.visionOS], scheme: "Sample", declared: [.iOS, .macOS])
        }
        let text = expected.description
        #expect(text.contains("The scheme Sample does not build for visionos"))
        #expect(text.contains("its platforms are ios macos"))
        #expect(text.contains("Pass another scheme"))
        // An unknown name still fails as before, before the scheme's set is consulted.
        #expect(throws: PlatformListError.self) {
            try AppPlatforms.requested("tvos", declared: [.iOS])
        }
    }
}
