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

    @Test("without gathered facts the default scheme builds for iOS, macOS and visionOS")
    func placeholder() {
        // Given: a test process, which installs no facts loader.
        // When / Then: the placeholder leaves out the watch and the TV, whose runtimes have pins of their
        // own that `machine` would otherwise ask for.
        #expect(AppPlatforms.declared == [.iOS, .macOS, .visionOS])
        #expect(AppContext.placeholder.platforms == [.iOS, .macOS, .visionOS])
    }

    @Test("the tested platforms add the tests scheme's to the default scheme's")
    func edPlatforms() {
        // Given: an app whose watch UI-test target sits on the tests scheme only.
        let app = AppContext(name: "Example",
                             schemePlatforms: ["Example": [.iOS], "Example-Tests": [.iOS, .watchOS], "Other": [.macOS]])

        // When / Then: the default scheme's plus the tests scheme's, in Platform order; other schemes do not
        // count, and releases still follow the default scheme alone.
        #expect(app.testedPlatforms == [.iOS, .watchOS])
        #expect(app.platforms == [.iOS])
        #expect(AppContext(name: "Example", schemePlatforms: ["Example": [.macOS]]).testedPlatforms == [.macOS])
    }

    @Test("tvOS counts when the default scheme or the tests scheme builds for it, and only then", arguments: [
        (["Example": [Platform.iOS, .tvOS]], true),
        (["Example": [.iOS], "Example-Tests": [.iOS, .tvOS]], true),
        (["Example": [.iOS], "Example-Tests": [.iOS], "Other": [.tvOS]], false)
    ])
    func tvCounts(schemes: [String: [Platform]], counts: Bool) {
        // Given: an app with tvOS on its default scheme, on its tests scheme only, or on another scheme only.
        let app = AppContext(name: "Example", schemePlatforms: schemes)

        // When / Then: the tested platforms and the matrix columns hold tvOS in the first two alone.
        #expect(app.testedPlatforms == (counts ? [.iOS, .tvOS] : [.iOS]))
        #expect(app.testMatrixPlatforms == (counts ? [.iOS, .tvOS] : [.iOS]))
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
        #expect(AppPlatforms.simulatorPlatforms(Platform.allCases) == [.iOS, .visionOS, .watchOS, .tvOS])
    }

    @Test("the release default is the scheme's platforms")
    func releaseDefault() throws {
        // Given: a scheme on iOS and macOS
        // When: --platforms is absent
        // Then: the targets are the scheme's platforms
        #expect(try AppPlatforms.requested(nil, scheme: "Sample", declared: [.iOS, .macOS]) == [.iOS, .macOS])
        #expect(try AppPlatforms.requested(nil, declared: Platform.releasable) == Platform.releasable)
        #expect(try AppPlatforms.requested("macos", scheme: "Sample", declared: [.iOS, .macOS]) == [.macOS])
    }

    @Test("the release default leaves out a watch the scheme also builds; naming it is refused")
    func releaseLeavesOutWatch() throws {
        // Given: a scheme that builds the iOS app and its watch app.
        let declared: [Platform] = [.iOS, .watchOS]

        // When: --platforms is absent. Then: iOS alone, since the watch app ships inside it.
        #expect(try AppPlatforms.requested(nil, scheme: "Sample", declared: declared) == [.iOS])

        // When: --platforms names the watch. Then: refused, with the test-and-build line.
        #expect(throws: PlatformSupportError(platform: .watchOS, command: "--platforms")) {
            try AppPlatforms.requested("ios,watchos", scheme: "Sample", declared: declared)
        }
    }

    @Test("the release default holds tvOS when the default scheme builds it, and --platforms narrows it")
    func releaseHoldsTV() throws {
        // Given: an app whose default scheme builds for four platforms.
        let declared: [Platform] = [.iOS, .macOS, .visionOS, .tvOS]

        // When: --platforms is absent. Then: all four.
        #expect(try AppPlatforms.requested(nil, scheme: "Sample", declared: declared) == declared)

        // When: --platforms names some. Then: those alone, tvOS by itself or left out.
        #expect(try AppPlatforms.requested("tvos", scheme: "Sample", declared: declared) == [.tvOS])
        #expect(try AppPlatforms.requested("ios,macos", scheme: "Sample", declared: declared) == [.iOS, .macOS])
    }

    @Test("tvOS on the tests scheme only is not released, and keeps its test-matrix column")
    func tvOnTestsSchemeIsNotReleased() throws {
        // Given: an app that builds for tvOS on its tests scheme alone.
        let app = AppContext(name: "Example", schemePlatforms: ["Example": [.iOS], "Example-Tests": [.iOS, .tvOS]])

        // When / Then: the release default is iOS, and naming tvOS is refused as outside the default scheme.
        #expect(try AppPlatforms.requested(nil, scheme: app.name, declared: app.platforms) == [.iOS])
        #expect(throws: AppPlatformsError.undeclared([.tvOS], scheme: "Example", declared: [.iOS])) {
            try AppPlatforms.requested("ios,tvos", scheme: app.name, declared: app.platforms)
        }
        #expect(app.testMatrixPlatforms == [.iOS, .tvOS])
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
            try AppPlatforms.requested("android", declared: [.iOS])
        }
    }

    @Test("a simulator command refuses a platform no tested scheme builds for, naming only the manifest as the way out")
    func refusesUntested() throws {
        // Given: an app whose default and tests schemes build for iOS and macOS.
        let tested: [Platform] = [.iOS, .macOS]

        // When: the watch is asked for. Then: refused, naming both schemes and their platforms.
        let expected = AppPlatformsError.untested([.watchOS], app: "Sample", tested: tested)
        #expect(throws: expected) {
            try AppPlatforms.requireTested([.watchOS], app: "Sample", tested: tested)
        }
        // Then: the text offers no scheme to pass, since sim-ensure, sim-reset and sim-erase take none.
        #expect(expected.description == """
        The app's default scheme Sample and its tests scheme Sample-Tests do not build for watchos: their \
        platforms are ios macos. Add the destination to a target of one of them in the Tuist manifest and \
        run `mise run generate`.
        """)
        #expect(!expected.description.contains("Pass another scheme"))

        // When: a tested platform is asked for. Then: it passes through.
        #expect(try AppPlatforms.requireTested([.iOS], app: "Sample", tested: tested) == [.iOS])
    }
}
