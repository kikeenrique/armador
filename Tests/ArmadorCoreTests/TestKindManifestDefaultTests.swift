//
//  TestKindManifestDefaultTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("TestKindManifest — a default of `func target(name:…)` however the signature is laid out")
struct TestKindManifestDefaultTests {
    /// `func target(name:…)` signatures as a formatter may lay them out, each with the deployment targets
    /// its default comes to: the default on the line that closes the list, as an identifier and as a literal
    /// with nested parentheses and commas, every parameter on one line, and a parameter alone on its line.
    private static let signatures: [(String, [Platform: String])] = [
        (
            """
            func target(name: String,
                        destinations: Destinations = [.iPhone, .iPad],
                        deploymentTargets: DeploymentTargets = testDeploymentTargets) -> Target {
            """,
            [.iOS: "17.0", .macOS: "14.0"]
        ),
        (
            """
            func target(name: String,
                        destinations: Destinations = [.iPhone, .iPad],
                        deploymentTargets: DeploymentTargets = .multiplatform(iOS: "18.0", macOS: "15.0")) -> Target {
            """,
            [.iOS: "18.0", .macOS: "15.0"]
        ),
        (
            """
            func target(name: String, deploymentTargets: DeploymentTargets = .iOS("19.0"), product: Product) -> Target {
            """,
            [.iOS: "19.0"]
        ),
        (
            """
            func target(name: String,
                        deploymentTargets: DeploymentTargets = .iOS("20.0"),
                        product: Product) -> Target {
            """,
            [.iOS: "20.0"]
        )
    ]

    @Test("a call and a signature a formatter broke after the parenthesis or the colon are still found")
    func rewrappedCall() throws {
        // Given: the helper's signature and the unit call, each with its first argument on a line of its own.
        let files = [
            "Helpers/Module+Target.swift": """
            func target(
                name: String,
                deploymentTargets: DeploymentTargets = .iOS("21.0"),
                product: Product
            ) -> Target {
            """,
            "Helpers/Module+UnitTests.swift": """
            var unitTestTargets: [Target] {
                [target(
                    name:
                        unitTestsTargetName,
                    destinations: [.iPhone, .iPad],
                    product: .unitTests
                )]
            }
            """
        ]

        // When: the unit declaration is read.
        let unit = try TestKindManifest(kind: .unit, files: files)

        // Then: the call's destinations and the signature's default are read, at their own lines.
        #expect(unit.platforms == [.iOS])
        #expect(unit.deploymentTargets == [.iOS: "21.0"])
        #expect(unit.destinationsPath == "Helpers/Module+UnitTests.swift" && unit.destinationsLine == 5)
    }

    @Test("a default is read up to the end of its parameter, however the signature is laid out",
          arguments: signatures)
    func defaultEndsWithItsParameter(signature: String, expected: [Platform: String]) throws {
        // Given: helpers whose target function is declared by `signature`, with a property the identifier
        // default names, and an accessibility call that leaves its deployment targets to the default.
        let files = [
            "Helpers/Module+Target.swift": """
            extension Module {
                \(signature)
                    .target(name: name)
                }

                var testDeploymentTargets: DeploymentTargets {
                    .multiplatform(iOS: "17.0", macOS: "14.0")
                }
            }
            """,
            "Helpers/Module+AccessibilityTests.swift": """
            extension Module {
                var accessibilityTestTargets: [Target] {
                    [target(name: accessibilityTestsTargetName,
                            destinations: [.iPhone, .iPad],
                            product: .unitTests)]
                }
            }
            """
        ]

        // When: the accessibility declaration is read.
        let accessibility = try TestKindManifest(kind: .accessibility, files: files)

        // Then: the default stops where its parameter does, so the property or the literal is read whole.
        #expect(accessibility.deploymentTargets == expected)
    }
}
