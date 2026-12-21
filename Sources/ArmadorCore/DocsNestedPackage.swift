//
//  DocsNestedPackage.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A Swift package nested in an app's repository (``NestedPackages``), as `docs --check` judges it: its
/// folder and its documented modules. An app's generated workspace lists no scheme for such a package,
/// so each module is doc-built through `swift package` and `docc convert` (``DocsNestedDocc``).
///
/// Each target's folder and catalog are repository-relative (`<folder>/<path>`), so ``DocsPackageModules``
/// works unchanged and the catalog path is the one `docc convert` is given from the repository's root.
public struct DocsNestedPackage: Equatable, Sendable {
    /// The package's folder at the repository's first level.
    public let folder: String
    /// The package's documented modules, in the manifest's order.
    public let modules: [DocsPackageModule]

    public init(folder: String, modules: [DocsPackageModule]) {
        self.folder = folder
        self.modules = modules
    }

    /// The package in `folder` as `dump-package` describes it, with `catalogPaths`
    /// (``catalogPaths(folder:package:root:fileManager:)``), repository-relative, matched to its targets.
    public init(folder: String, package: GatheredPackage, catalogPaths: [String]) {
        self.init(folder: folder,
                  modules: DocsPackageModules.modules(package: Self.rerooted(package, under: folder),
                                                      catalogPaths: catalogPaths))
    }

    /// `package` with each target's folder, relative to the package, made relative to the repository.
    public static func rerooted(_ package: GatheredPackage, under folder: String) -> GatheredPackage {
        GatheredPackage(name: package.name,
                        targets: package.targets.map { target in
                            GatheredPackageTarget(name: target.name, type: target.type, path: folder + "/" + target.path)
                        },
                        products: package.products)
    }

    /// The catalogs in the documented targets' folders of the package in `folder`, repository-relative,
    /// sorted.
    public static func catalogPaths(folder: String,
                                    package: GatheredPackage,
                                    root: URL,
                                    fileManager: FileManager = .default) -> [String] {
        DocsPackageModules.catalogPaths(root: root, package: rerooted(package, under: folder), fileManager: fileManager)
    }

    /// The line a check stops with when the package in `folder` cannot be read.
    public static func unreadableLine(folder: String) -> String {
        "✗ docs --check: cannot read the nested package \(folder) with `swift package dump-package`."
    }
}
