//
//  TuistManifestCheckError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `armador manifest-check` cannot type-check the manifests at all — each one a setup problem,
/// not a finding in a manifest.
public enum TuistManifestCheckError: Error, Equatable, CustomStringConvertible {
    /// No `tuist` on `PATH`.
    case tuistNotOnPath
    /// `ProjectDescription.swiftmodule` is not beside the `tuist` executable, so Tuist has moved it.
    case projectDescriptionMissing(expected: String)
    /// The toolchain has no `PackageDescription.swiftmodule` where SwiftPM keeps it.
    case packageDescriptionMissing(expected: String)
    /// `Tuist/Package.swift` has no `// swift-tools-version:` line.
    case toolsVersionMissing(file: String)

    /// One line naming the problem and where to look.
    public var description: String {
        switch self {
        case .tuistNotOnPath:
            "no `tuist` on PATH — run `mise install`"
        case let .projectDescriptionMissing(expected):
            "Tuist's ProjectDescription module is not at \(expected): this Tuist release lays its files out " +
                "differently, so TuistManifestCheck.projectDescriptionDirectory must follow it"
        case let .packageDescriptionMissing(expected):
            "the toolchain has no PackageDescription.swiftmodule in \(expected)"
        case let .toolsVersionMissing(file):
            "\(file): no `// swift-tools-version:` line"
        }
    }
}
