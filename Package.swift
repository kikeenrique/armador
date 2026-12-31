//
//  Package.swift
//  Armador · Manifests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

// swift-tools-version: 6.2
//
//  Armador — the project-tooling playmaker (ADR-0003): a standalone package built with `swift build`,
//  decoupled from the Tuist app graph, behind the thin `mise` task shims.
//

import PackageDescription

// The measures lane runs `armador` on Linux, so the whole package must compile there. Linux-only
// products (`Crypto` for CryptoKit's SHA256, `SystemPackage` for System) are linked with
// `.when(platforms: [.linux])`, never inside `#if os(Linux)`: a manifest's `#if` tests the host that
// evaluates it, so a cross-compile from a Mac would drop the dependency.

// The zero-warnings policy, as the Tuist project's `SWIFT_TREAT_WARNINGS_AS_ERRORS` holds it for the
// app: every target of this package fails on a compiler warning, on every host and in both
// configurations. Not `unsafeFlags`, so the package stays consumable; SwiftPM drops the setting for a
// remote dependency and silences its warnings instead (SE-0480).
let warningsAsErrors: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "Armador",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "armador", targets: ["armador"]),
        .library(name: "ReleaseCore", targets: ["ReleaseCore"]),
        .library(name: "ArmadorCore", targets: ["ArmadorCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
        // ASC API client for the `status` and `game-center` commands — altool uploads but cannot query.
        .package(url: "https://github.com/MortenGregersen/Bagbutik", from: "24.2.2"),
        // Held on 3.x: Bagbutik declares swift-crypto `from: "3.12.3"`, so 4 and later cannot resolve.
        .package(url: "https://github.com/apple/swift-crypto", from: "3.0.0"),
        // Every status line goes through one `Logger`, rendered by `ArmadorLogHandler`
        // (specs/build-and-commands.md § armador output).
        .package(url: "https://github.com/apple/swift-log", from: "1.15.0"),
        // `Shell` launches every child through it (specs/build-and-commands.md § armador's `Shell`).
        .package(url: "https://github.com/swiftlang/swift-subprocess", from: "1.0.1"),
        // `FileDescriptor` for `Shell`'s pipe and stdin file: Apple platforms take it from the SDK's
        // System framework, Linux from this package's `SystemPackage`.
        .package(url: "https://github.com/apple/swift-system", from: "1.5.0")
    ],
    targets: [
        // Pure release-domain logic plus `Shell` and the log handler; no ArgumentParser, so it stays
        // trivially unit-testable.
        .target(name: "ReleaseCore",
                dependencies: [
                    .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
                    .product(name: "Logging", package: "swift-log"),
                    .product(name: "Subprocess", package: "swift-subprocess"),
                    .product(name: "SystemPackage", package: "swift-system", condition: .when(platforms: [.linux]))
                ],
                swiftSettings: warningsAsErrors),
        // Pure, unit-tested logic of every other command family; reuses ReleaseCore's `Shell` and `Platform`.
        .target(name: "ArmadorCore", dependencies: ["ReleaseCore"], swiftSettings: warningsAsErrors),
        // The support files an app receives — the shared way of working, the shared lint rules, the
        // shared formatter settings and the shared mise task shims — as a resource bundle that sits
        // beside the executable. They are plain files, not text compiled into the binary; the one source
        // file names the bundle.
        .target(name: "ArmadorSupport",
                path: "Support",
                sources: ["SupportBundle.swift"],
                resources: [.copy("wow.md"), .copy("swiftlint.yml"), .copy("swift-format"), .copy("tasks")],
                swiftSettings: warningsAsErrors),
        .executableTarget(
            name: "armador",
            dependencies: [
                "ReleaseCore",
                "ArmadorCore",
                "ArmadorSupport",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "Logging", package: "swift-log"),
                // Only the two domains armador reads: the umbrella `Bagbutik` would compile every ASC domain.
                .product(name: "BagbutikAppStore", package: "Bagbutik"),
                .product(name: "BagbutikGameCenter", package: "Bagbutik")
            ],
            swiftSettings: warningsAsErrors
        ),
        // The executable's own code that a wrong request or a misread answer would break: its App Store
        // Connect reader, against canned answers.
        .testTarget(
            name: "ArmadorCommandTests",
            dependencies: [
                "armador",
                "ArmadorCore",
                .product(name: "BagbutikGameCenter", package: "Bagbutik"),
                .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux]))
            ],
            swiftSettings: warningsAsErrors
        ),
        .testTarget(
            name: "ReleaseCoreTests",
            dependencies: ["ReleaseCore", .product(name: "Logging", package: "swift-log")],
            swiftSettings: warningsAsErrors
        ),
        .testTarget(
            name: "ArmadorCoreTests",
            dependencies: ["ArmadorCore", "ArmadorSupport"],
            swiftSettings: warningsAsErrors
        )
    ]
)
