//
//  Package.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

// swift-tools-version: 6.1
//
//  Package.swift
//  Armador — the project-tooling playmaker (ADR-0022)
//
//  Standalone tool package, decoupled from the Tuist app graph (built with `swift build`), matching
//  the `Projects/tools/` convention. Invoked by thin `mise` task shims — see mise/tasks/archive,
//  export, testflight, publish-release. Grew out of the TestFlight delivery CLI (ADR-0020, the
//  migration pilot); the `armador` executable is the single entry point, gaining build/test
//  subcommands as the shell tooling migrates (ADR-0022).
//

import PackageDescription

// ─── Linux support (measures CI lane) ────────────────────────────────────────────────────────────
// `armador measures` runs on ubuntu in a Swift container (.github/workflows/measures.yml), so the one
// executable — ReleaseCore included — must COMPILE on Linux. The only Apple-only import in the package
// is CryptoKit (ReleaseCore/Checksum.swift); swift-crypto's `Crypto` module has the identical SHA256
// API. It is added ONLY when the manifest is evaluated on Linux, so a macOS `mise install` resolves
// and builds exactly what it did before — no extra dependency, no extra compile, no Package.resolved
// churn on the platform every developer uses. The Linux resolve writes its own resolved file in CI,
// which is never committed (the lane stages only the measures document).
#if os(Linux)
    let linuxCryptoPackage: [Package.Dependency] = [
        .package(url: "https://github.com/apple/swift-crypto", from: "3.0.0")
    ]
    let linuxCryptoProduct: [Target.Dependency] = [
        .product(name: "Crypto", package: "swift-crypto")
    ]
#else
    let linuxCryptoPackage: [Package.Dependency] = []
    let linuxCryptoProduct: [Target.Dependency] = []
#endif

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
        // ASC API client for the `status` command (build processing state) — altool only uploads, it
        // can't query. Bagbutik is generated from Apple's OpenAPI spec, so endpoint coverage stays current.
        .package(url: "https://github.com/MortenGregersen/Bagbutik", from: "22.0.0")
    ] + linuxCryptoPackage,
    targets: [
        // Pure, testable core: version computation, ExportOptions templating, the Codable manifest,
        // checksums, and the process runner. No ArgumentParser dependency so it stays trivially unit-testable.
        .target(name: "ReleaseCore", dependencies: linuxCryptoProduct),
        // Testable logic for the migrated mise tasks (ADR-0022): build/test destination resolution and
        // invocation assembly. Release-domain logic stays in ReleaseCore; this reuses its Shell/Platform.
        .target(name: "ArmadorCore", dependencies: ["ReleaseCore"]),
        .executableTarget(
            name: "armador",
            dependencies: [
                "ReleaseCore",
                "ArmadorCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                // Only the App Store domain (builds endpoint) — not the umbrella `Bagbutik`, which would
                // compile every ASC domain (TestFlight/GameCenter/XcodeCloud/…). Pulls Core + Models transitively.
                .product(name: "Bagbutik-AppStore", package: "Bagbutik")
            ]
        ),
        .testTarget(
            name: "ReleaseCoreTests",
            dependencies: ["ReleaseCore"]
        ),
        .testTarget(
            name: "ArmadorCoreTests",
            dependencies: ["ArmadorCore"]
        )
    ]
)
