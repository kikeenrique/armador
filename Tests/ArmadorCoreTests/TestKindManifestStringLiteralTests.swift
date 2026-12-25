//
//  TestKindManifestStringLiteralTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("TestKindManifest — punctuation inside a string literal is not structure")
struct TestKindManifestStringLiteralTests {
    /// A deployment-targets literal with a comma inside a string, and one with a closing parenthesis inside
    /// a string, each with the deployment targets it comes to.
    private static let literals: [(String, [Platform: String])] = [
        (#".multiplatform(iOS: "17.0, later", macOS: "14.0")"#, [.iOS: "17.0, later", .macOS: "14.0"]),
        (#".multiplatform(iOS: "17.0)", macOS: "14.0")"#, [.iOS: "17.0)", .macOS: "14.0"]),
        (#".multiplatform(iOS: "17.0", tvOS: "17.0")"#, [.iOS: "17.0", .tvOS: "17.0"]),
        (#".tvOS("17.0")"#, [.tvOS: "17.0"])
    ]

    @Test("a call's arguments are split around the punctuation inside a string", arguments: literals)
    func callArgumentsSkipStrings(literal: String, expected: [Platform: String]) throws {
        // Given: an accessibility call that passes `literal` before its own destinations, and a helper whose
        // defaults differ from both, so an argument read wrongly falls back to a default.
        let files = [
            "Helpers/Module+Target.swift": """
            extension Module {
                func target(name: String,
                            destinations: Destinations = [.iPhone, .iPad],
                            deploymentTargets: DeploymentTargets = .iOS("16.0")) -> Target {
                    .target(name: name)
                }
            }
            """,
            "Helpers/Module+AccessibilityTests.swift": """
            extension Module {
                var accessibilityTestTargets: [Target] {
                    [target(name: accessibilityTestsTargetName,
                            deploymentTargets: \(literal),
                            destinations: [.iPhone],
                            product: .unitTests)]
                }
            }
            """
        ]

        // When: the accessibility declaration is read.
        let accessibility = try TestKindManifest(kind: .accessibility, files: files)

        // Then: the string's comma or parenthesis neither splits nor closes anything, so both arguments
        // are the call's own.
        #expect(accessibility.deploymentTargets == expected)
        #expect(accessibility.destinations == ["iPhone"])
    }

    @Test("a parameter's default is read around the punctuation inside a string", arguments: literals)
    func defaultSkipsStrings(literal: String, expected: [Platform: String]) throws {
        // Given: a helper whose deployment-targets default is `literal`, and an accessibility call that
        // leaves the deployment targets to it.
        let files = [
            "Helpers/Module+Target.swift": """
            extension Module {
                func target(name: String,
                            destinations: Destinations = [.iPhone, .iPad],
                            deploymentTargets: DeploymentTargets = \(literal)) -> Target {
                    .target(name: name)
                }
            }
            """,
            "Helpers/Module+AccessibilityTests.swift": """
            extension Module {
                var accessibilityTestTargets: [Target] {
                    [target(name: accessibilityTestsTargetName,
                            destinations: [.iPhone],
                            product: .unitTests)]
                }
            }
            """
        ]

        // When: the accessibility declaration is read.
        let accessibility = try TestKindManifest(kind: .accessibility, files: files)

        // Then: the default is read whole, the string's punctuation included.
        #expect(accessibility.deploymentTargets == expected)
    }
}
