//
//  TestBuildMode.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Whether `armador test` builds and tests in one action, only builds the test products into an
/// `.xctestproducts` bundle, or only runs tests out of one — so one machine can build and another test
/// (`specs/build-and-commands.md` § Build once, test elsewhere).
///
/// `.xctestproducts` is Xcode's unified test-product format (`man xcodebuild` § -testProductsPath): one
/// bundle holding the products and the run specifications, so a single path to hand between machines,
/// unlike `-xctestrun` plus a copied `Build/Products` tree.
public enum TestBuildMode: Sendable, Equatable {
    /// `xcodebuild test`: build and run in one action — every lane's mode.
    case buildAndTest
    /// `xcodebuild build-for-testing -testProductsPath <products>`: build only, write the bundle.
    case buildForTesting(products: URL)
    /// `xcodebuild test-without-building -testProductsPath <products>`: run only, from the bundle.
    case testWithoutBuilding(products: URL)

    /// The xcodebuild action this mode runs.
    public var action: String {
        switch self {
        case .buildAndTest:
            "test"
        case .buildForTesting:
            "build-for-testing"
        case .testWithoutBuilding:
            "test-without-building"
        }
    }

    /// Whether the run executes tests. A build-for-testing run executes none, so the per-test flags,
    /// the device boot and the 0-test tripwire do not apply to it.
    public var runsTests: Bool {
        switch self {
        case .buildAndTest,
             .testWithoutBuilding:
            true
        case .buildForTesting:
            false
        }
    }

    /// Whether the run compiles — every mode but test-without-building, which must not need the
    /// generated workspace at all.
    public var builds: Bool {
        switch self {
        case .buildAndTest,
             .buildForTesting:
            true
        case .testWithoutBuilding:
            false
        }
    }

    /// Why `--clean` is refused in this mode, or `nil` when the mode builds and so can clean first.
    public var cleanRefusal: String? {
        builds ? nil : "--clean needs a run that builds; --without-building compiles nothing"
    }

    /// The `.xctestproducts` bundle this mode writes or reads, or `nil` for build-and-test.
    public var testProducts: URL? {
        switch self {
        case .buildAndTest:
            nil
        case let .buildForTesting(products),
             let .testWithoutBuilding(products):
            products
        }
    }

    /// The pre-run `▶ mode:` line, e.g. `test-without-building from build/Spike.xctestproducts`.
    public var summary: String {
        switch self {
        case .buildAndTest:
            "test (build and run)"
        case let .buildForTesting(products):
            "build-for-testing into \(products.path)"
        case let .testWithoutBuilding(products):
            "test-without-building from \(products.path)"
        }
    }

    /// The mode a command line asked for, or the message that rejects it.
    ///
    /// `--build-for-testing` and `--without-building` exclude each other, each needs
    /// `--test-products <path>`, and `--test-products` alone names no mode. A relative path is resolved
    /// against `root` (the repository root armador already works from), never the shell's directory.
    ///
    /// - Parameters:
    ///   - buildForTesting: Whether `--build-for-testing` was typed.
    ///   - withoutBuilding: Whether `--without-building` was typed.
    ///   - testProducts: The `--test-products` value, or `nil` when not typed.
    ///   - root: The directory a relative `testProducts` is resolved against.
    /// - Returns: The mode, or a validation message when the combination is invalid.
    public static func resolve(buildForTesting: Bool,
                               withoutBuilding: Bool,
                               testProducts: String?,
                               root: URL) -> Result<TestBuildMode, TestBuildModeError> {
        if buildForTesting, withoutBuilding {
            return .failure(TestBuildModeError("--build-for-testing and --without-building exclude each other"))
        }
        guard buildForTesting || withoutBuilding else {
            guard testProducts == nil else {
                return .failure(TestBuildModeError(
                    "--test-products needs --build-for-testing or --without-building"
                ))
            }
            return .success(.buildAndTest)
        }
        guard let testProducts, !testProducts.isEmpty else {
            let flag = buildForTesting ? "--build-for-testing" : "--without-building"
            return .failure(TestBuildModeError("\(flag) needs --test-products <path>.xctestproducts"))
        }
        let products = (testProducts.hasPrefix("/")
            ? URL(fileURLWithPath: testProducts)
            : root.appendingPathComponent(testProducts)).standardizedFileURL
        return .success(buildForTesting ? .buildForTesting(products: products) : .testWithoutBuilding(products: products))
    }
}
