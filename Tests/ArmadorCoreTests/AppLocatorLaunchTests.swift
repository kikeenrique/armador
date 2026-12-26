//
//  AppLocatorLaunchTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// Which built `.app` `run` and `shot` take, and the bundle id they launch it by.
@Suite("AppLocator — the app to launch and its bundle id")
struct AppLocatorLaunchTests {
    private static let released: [Platform] = [.iOS, .macOS, .visionOS]

    /// Facts of one project: a scheme with one app on every platform, a scheme with an iOS app target and
    /// a tvOS one after it, a scheme with two iOS apps, and one that builds a framework only.
    private static let facts: GatheredFacts = {
        let everywhere = ["iPhone", "mac", "appleVision", "appleTv"]
        let targets = [
            GatheredTarget(name: "Single", product: "app", bundleId: "com.example.single", destinations: everywhere),
            GatheredTarget(name: "PhoneApp", product: "app", bundleId: "com.example.phone", destinations: ["iPhone"]),
            GatheredTarget(name: "TVApp", product: "app", bundleId: "com.example.tv", destinations: ["appleTv"]),
            GatheredTarget(name: "OtherPhoneApp", product: "app", bundleId: "com.example.other", destinations: ["iPhone"]),
            GatheredTarget(name: "Kit", product: "framework", bundleId: "com.example.kit", destinations: everywhere)
        ]
        let schemes = [
            GatheredScheme(name: "Single", buildTargets: ["Kit", "Single"]),
            GatheredScheme(name: "Split", buildTargets: ["PhoneApp", "TVApp"]),
            GatheredScheme(name: "Twins", buildTargets: ["PhoneApp", "OtherPhoneApp"]),
            GatheredScheme(name: "Kit", buildTargets: ["Kit"])
        ]
        let project = GatheredProject(name: "Example", path: "", organizationName: nil, targets: targets, schemes: schemes)
        return GatheredFacts(armadorVersion: "1.0.0",
                             stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                             tuistDirectory: "",
                             workspaceName: nil,
                             workspaceSchemes: [],
                             projects: [project],
                             organizationName: nil,
                             fileHeaderTemplate: nil,
                             fileHeaderTemplateFile: nil,
                             compatibleXcodeVersions: nil,
                             defaultScheme: "Single",
                             tasks: [],
                             taskFiles: [])
    }()

    /// One target's block as `-showBuildSettings` prints it.
    private static func block(_ target: String, directory: String, product: String) -> String {
        """
        Build settings for action build and target \(target):
            ACTION = build
            BUILT_PRODUCTS_DIR = \(directory)
            FULL_PRODUCT_NAME = \(product)

        """
    }

    // MARK: - The product

    @Test("the app is found by its product's name when neither its target nor its scheme is called that")
    func productNamedApart() throws {
        // Given: a scheme `Example` whose framework comes first and whose app target `ExampleTV` makes
        // `Example Player.app`.
        let output = Self.block("Kit", directory: "/Products/Debug-appletvsimulator", product: "Kit.framework")
            + Self.block("ExampleTV", directory: "/Products/Debug-appletvsimulator", product: "Example Player.app")

        // When: the app is located, with its target known and without.
        let known = try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Example", target: "ExampleTV")
        let unknown = try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Example", target: nil)

        // Then: both give the app's own file, never the framework's nor the scheme's name.
        #expect(known == "/Products/Debug-appletvsimulator/Example Player.app")
        #expect(unknown == known)
    }

    @Test("among several apps the target's block gives both the folder and the name")
    func targetPicksItsBlock() throws {
        // Given: an iOS and a tvOS app target, whose blocks name a folder each; one name is quoted.
        let output = Self.block("PhoneApp", directory: "/Products/Debug-iphonesimulator", product: "Phone.app")
            + Self.block("\"TV App\"", directory: "/Products/Debug-appletvsimulator", product: "TV.app")

        // When/Then: each target gets its own folder and file.
        #expect(try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Split", target: "PhoneApp")
            == "/Products/Debug-iphonesimulator/Phone.app")
        #expect(try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Split", target: "TV App")
            == "/Products/Debug-appletvsimulator/TV.app")
    }

    @Test("with no target to go by, the app named as the scheme is taken, and no other is guessed")
    func schemeNameBreaksTheTie() throws {
        // Given: two app blocks, the second named as the scheme.
        let output = Self.block("Helper", directory: "/Products/Debug", product: "Helper.app")
            + Self.block("Main", directory: "/Products/Debug", product: "Example.app")

        // When/Then: the scheme's app; under a scheme that names neither, the scheme's name, not the first.
        #expect(try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Example", target: nil)
            == "/Products/Debug/Example.app")
        #expect(try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Unrelated", target: nil)
            == "/Products/Debug/Unrelated.app")
    }

    @Test("settings that name no product fall back to the scheme's name; without a folder it throws")
    func productFallback() throws {
        // Given: settings with the folder alone, and settings with nothing.
        let folderOnly = """
        Build settings for action build and target Example:
            BUILT_PRODUCTS_DIR = /Products/Debug-iphonesimulator
        """

        // When/Then: the scheme's name in that folder; no folder is the error it always was.
        #expect(try AppLocator.builtAppPath(fromBuildSettings: folderOnly, scheme: "Example", target: "Example")
            == "/Products/Debug-iphonesimulator/Example.app")
        #expect(throws: AppLocatorError.noBuiltProductsDir) {
            try AppLocator.builtAppPath(fromBuildSettings: "no settings here", scheme: "Example", target: nil)
        }
    }

    // MARK: - An app named as its scheme, with one app target

    @Test("one app target named as its scheme gives <scheme>.app in the first folder and the scheme's one bundle id",
          arguments: released)
    func singleAppIsUnchanged(platform: Platform) throws {
        // Given: that app's settings, and what the facts hold for the scheme with no platform asked.
        let output = Self.block("Kit", directory: "/Products/Debug-any", product: "Kit.framework")
            + Self.block("Single", directory: "/Products/Debug-any", product: "Single.app")
        let folder = try #require(AppLocator.builtProductsDir(fromBuildSettings: output))
        let schemeIdentifier = try #require(Self.facts.appContext.schemeBundleIdentifiers["Single"])

        // When: the target, the path and the bundle id are resolved for the platform.
        let target = AppLocator.appTarget(ofScheme: "Single", platform: platform, bundleIdentifier: nil, in: Self.facts)
        let path = try AppLocator.builtAppPath(fromBuildSettings: output, scheme: "Single", target: target)
        let identifier = try AppLocator.bundleIdentifier(forScheme: "Single",
                                                         platform: platform,
                                                         explicit: nil,
                                                         in: Self.facts)

        // Then: the scheme's name in the first folder, and the scheme's one identifier.
        #expect(path == "\(folder)/Single.app")
        #expect(identifier == schemeIdentifier)
    }

    // MARK: - The bundle id

    @Test("a scheme with an iOS app and a tvOS app gives each platform its own", arguments: [
        (Platform.iOS, "PhoneApp", "com.example.phone"),
        (Platform.tvOS, "TVApp", "com.example.tv")
    ])
    func appPerPlatform(platform: Platform, target: String, identifier: String) throws {
        // Given/When: the scheme's app is resolved for the platform.
        let foundTarget = AppLocator.appTarget(ofScheme: "Split", platform: platform, bundleIdentifier: nil, in: Self.facts)
        let foundIdentifier = try AppLocator.bundleIdentifier(forScheme: "Split",
                                                              platform: platform,
                                                              explicit: nil,
                                                              in: Self.facts)

        // Then: the target and the id of that platform's app.
        #expect(foundTarget == target)
        #expect(foundIdentifier == identifier)
    }

    @Test("a scheme with no app for the platform stops, naming the platform and --bundle-id", arguments: [
        ("Split", Platform.macOS), ("Kit", .tvOS), ("Missing", .iOS)
    ])
    func noApp(scheme: String, platform: Platform) {
        // Given/When: a scheme whose apps run elsewhere, one with a framework only, and one unknown.
        let expected = AppLocatorError.noBundleIdentifier(scheme: scheme, platform: platform)
        #expect(throws: expected) {
            try AppLocator.bundleIdentifier(forScheme: scheme, platform: platform, explicit: nil, in: Self.facts)
        }

        // Then: the line says where, and the way out.
        #expect(expected.description.contains("'\(scheme)' on \(platform.rawValue)"))
        #expect(expected.description.contains("--bundle-id"))
    }

    @Test("two apps for one platform stop the launch, naming both; an explicit bundle id picks the app and its target")
    func severalApps() throws {
        // Given: a scheme that builds two iOS apps.
        let expected = AppLocatorError.severalBundleIdentifiers(scheme: "Twins",
                                                                platform: .iOS,
                                                                identifiers: ["com.example.phone", "com.example.other"])

        // When/Then: with no id typed it stops, and neither target is chosen.
        #expect(throws: expected) {
            try AppLocator.bundleIdentifier(forScheme: "Twins", platform: .iOS, explicit: nil, in: Self.facts)
        }
        #expect(expected.description == """
        scheme 'Twins' builds 2 apps for ios (com.example.phone, com.example.other) — pass the one to launch with --bundle-id
        """)
        #expect(AppLocator.appTarget(ofScheme: "Twins", platform: .iOS, bundleIdentifier: nil, in: Self.facts) == nil)

        // When/Then: the typed id wins, and the product is looked up under the same app's target.
        #expect(try AppLocator.bundleIdentifier(forScheme: "Twins",
                                                platform: .iOS,
                                                explicit: "com.example.other",
                                                in: Self.facts) == "com.example.other")
        #expect(AppLocator.appTarget(ofScheme: "Twins",
                                     platform: .iOS,
                                     bundleIdentifier: "com.example.other",
                                     in: Self.facts) == "OtherPhoneApp")
    }

    @Test("an explicit bundle id wins even when the facts know no app by it")
    func explicitUnknown() throws {
        // Given/When/Then: the id is taken as typed, and the scheme's only app is still the one launched.
        #expect(try AppLocator.bundleIdentifier(forScheme: "Kit",
                                                platform: .iOS,
                                                explicit: "com.explicit",
                                                in: Self.facts) == "com.explicit")
        #expect(AppLocator.appTarget(ofScheme: "Single",
                                     platform: .iOS,
                                     bundleIdentifier: "com.explicit",
                                     in: Self.facts) == "Single")
    }

    // MARK: - The tvOS build line

    @Test("run and shot on tvOS build and query one destination, the TV simulator's UDID", arguments: XcodebuildRoute.allCases)
    func tvBuildLine(route: XcodebuildRoute) throws {
        // Given: the invocation the flow makes for the checkout's TV simulator.
        let destination = try BuildDestination.resolve(.tvOS, simulatorUDID: "<udid>", environment: [:])
        let invocation = BuildInvocation(scheme: "Split",
                                         destination: destination,
                                         workspace: URL(fileURLWithPath: "/repo/Example.xcworkspace"))

        // When: the build and the settings query are composed.
        let build = route.buildLaunch(for: invocation).arguments
        let query = AppLocator.showBuildSettingsArguments(for: invocation)

        // Then: both carry the scheme, the TV destination and the workspace.
        let shared = [
            "-scheme", "Split",
            "-destination", "platform=tvOS Simulator,id=<udid>",
            "-workspace", "/repo/Example.xcworkspace"
        ]
        #expect(Array(build.suffix(shared.count)) == shared)
        #expect(Set(shared).isSubset(of: query))
    }
}
