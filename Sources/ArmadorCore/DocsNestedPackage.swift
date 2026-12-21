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
/// so each module is doc-built through the package itself, in its folder, as a root package's is.
///
/// Each target's folder and catalog are repository-relative (`<folder>/<path>`), so
/// ``DocsPackageModules`` and the verdict's folder marker (``DocsCheckVerdict/init(folder:log:exitStatus:)``)
/// work unchanged on a log that names files by absolute path.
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

    /// The package's DerivedData: absolute, because the docbuild runs in the package's folder, and one
    /// sub-folder of the check's own (``DocsCheckInvocation/buildDirectory``) per package, so its
    /// products never mix with the app's workspace build.
    public func buildDirectory(root: URL) -> String {
        root.appendingPathComponent(DocsCheckInvocation.buildDirectory).appendingPathComponent(folder).path
    }

    /// `xcodebuild`'s arguments to check `module` of this package, run in the package's folder.
    public func xcodebuildArguments(module: DocsPackageModule,
                                    root: URL,
                                    skipTargets: [String] = DocsCheckInvocation.skipTargets) -> [String] {
        DocsCheckInvocation.packageXcodebuildArguments(scheme: module.scheme,
                                                       derivedDataPath: buildDirectory(root: root),
                                                       skipTargets: skipTargets)
    }
}
