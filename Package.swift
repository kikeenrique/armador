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
// executable — ReleaseCore included — must COMPILE on Linux. CryptoKit is Apple-only
// (ReleaseCore/Checksum.swift); swift-crypto's `Crypto` module has the identical SHA256 API. The
// package is declared unconditionally — it is already in the graph through Bagbutik, so the resolved
// pins do not change — and ReleaseCore links the product only `.when(platforms: [.linux])`, so macOS
// builds exactly what they did before. NOT `#if os(Linux)` around the declaration: a manifest's `#if`
// tests the HOST evaluating it, not the target, so a cross-compile from a Mac with the Static Linux
// SDK silently dropped the dependency and failed with "no such module 'Crypto'".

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
        .package(url: "https://github.com/MortenGregersen/Bagbutik", from: "22.0.0"),
        .package(url: "https://github.com/apple/swift-crypto", from: "3.0.0"),
        // Apple's logging API: every armador status line goes through one `Logger`, rendered by our own
        // `ArmadorLogHandler` (ReleaseCore) as `<UTC timestamp> [level:] <message>` on the stream the
        // line always used. Pure Swift, so it builds on the Linux measures lane unchanged.
        .package(url: "https://github.com/apple/swift-log", from: "1.15.0"),
        // The Swift project's process-launching package: `Shell` runs every child through it instead of
        // our own Foundation `Process` + pipe-reader code (TC-155). Async, and it builds on Linux.
        .package(url: "https://github.com/swiftlang/swift-subprocess", from: "1.0.1"),
        // `FileDescriptor` for `Shell.pipe`'s hand-wired pipe and `run`'s stdin file. Apple platforms
        // take it from the SDK's System framework; on Linux it is this package's `SystemPackage`
        // module — already in the graph through swift-subprocess, so the resolved pins do not change.
        .package(url: "https://github.com/apple/swift-system", from: "1.5.0")
    ],
    targets: [
        // Pure, testable core: version computation, ExportOptions templating, the Codable manifest,
        // checksums, and the process runner. No ArgumentParser dependency so it stays trivially unit-testable.
        .target(name: "ReleaseCore", dependencies: [
            .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
            // `Shell`'s `→ <command>` echo and the log handler itself live here.
            .product(name: "Logging", package: "swift-log"),
            // `Shell`'s async runner (TC-155).
            .product(name: "Subprocess", package: "swift-subprocess"),
            // Linked on Linux only, the same `.when(platforms:)` pattern as `Crypto` above.
            .product(name: "SystemPackage", package: "swift-system", condition: .when(platforms: [.linux]))
        ]),
        // Testable logic for the migrated mise tasks (ADR-0022): build/test destination resolution and
        // invocation assembly. Release-domain logic stays in ReleaseCore; this reuses its Shell/Platform.
        .target(name: "ArmadorCore", dependencies: ["ReleaseCore"]),
        .executableTarget(
            name: "armador",
            dependencies: [
                "ReleaseCore",
                "ArmadorCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "Logging", package: "swift-log"),
                // Only the App Store domain (builds endpoint) — not the umbrella `Bagbutik`, which would
                // compile every ASC domain (TestFlight/GameCenter/XcodeCloud/…). Pulls Core + Models transitively.
                .product(name: "Bagbutik-AppStore", package: "Bagbutik")
            ]
        ),
        .testTarget(
            name: "ReleaseCoreTests",
            dependencies: ["ReleaseCore", .product(name: "Logging", package: "swift-log")]
        ),
        .testTarget(
            name: "ArmadorCoreTests",
            dependencies: ["ArmadorCore"]
        )
    ]
)
