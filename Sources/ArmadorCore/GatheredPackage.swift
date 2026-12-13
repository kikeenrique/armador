//
//  GatheredPackage.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador generate` gathers from a Swift package's `swift package dump-package`: its name,
/// which is the app's name, its targets with their folders, and its products' names.
public struct GatheredPackage: Codable, Equatable, Sendable {
    /// The manifest of a Swift package, at the repository root.
    public static let manifest = "Package.swift"

    public let name: String
    /// Every target, in the manifest's order.
    public let targets: [GatheredPackageTarget]
    /// The products' names, in the manifest's order.
    public let products: [String]

    /// What `code-style-fix` and `code-style-headers` read when no path is given: every target's folder,
    /// each once in the manifest's order, then `Package.swift`.
    public var codeStyleDefaultPaths: [String] {
        var seen: Set<String> = []
        return (targets.map(\.path) + [Self.manifest]).filter { seen.insert($0).inserted }
    }

    public init(name: String, targets: [GatheredPackageTarget], products: [String]) {
        self.name = name
        self.targets = targets
        self.products = products
    }

    /// The package `dump` describes, each target's folder resolved (``GatheredPackageTarget/init(_:)``).
    public init(_ dump: SwiftPackageDump) {
        self.init(name: dump.name,
                  targets: dump.targets.map(GatheredPackageTarget.init),
                  products: dump.products.map(\.name))
    }

    /// The target whose folder holds the repository-relative `path`; the longest folder wins, so a
    /// target nested in another's folder keeps its own files.
    public func target(containing path: String) -> GatheredPackageTarget? {
        targets.filter { $0.contains(path) }.max { $0.path.count < $1.path.count }
    }
}
