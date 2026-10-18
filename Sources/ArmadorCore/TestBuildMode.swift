//
//  TestBuildMode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Whether `armador test` builds and tests in one xcodebuild action (the default, `test`), only BUILDS
//  the test products into an `.xctestproducts` bundle (`build-for-testing -testProductsPath`), or only
//  RUNS tests out of such a bundle (`test-without-building -testProductsPath`). The two split modes let
//  one machine build and another test without compiling. No CI lane uses them today; the PR lane's
//  macOS job did until 2026-10-18 (`documentation/specs/build-and-commands.md` § Build once, test elsewhere).
//
//  `.xctestproducts` is Xcode's "unified test product format" (Xcode 15 release notes; `man xcodebuild`
//  § -testProductsPath): ONE bundle holding the built test products AND the run specifications, so it is
//  a single path to hand between machines — chosen over `-xctestrun <file>` plus a copied DerivedData
//  `Build/Products` tree, which is two coupled paths whose `.xctestrun` names the products relative to
//  itself. Per the man page, `-testProductsPath` cannot be combined with `-workspace` / `-project` for
//  `test-without-building`: that run reads everything it needs out of the bundle.
//

import Foundation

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
