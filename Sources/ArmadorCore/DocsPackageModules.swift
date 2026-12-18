//
//  DocsPackageModules.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Finding a Swift package's modules and their catalogs for `docs --check`, from the gathered package
/// (`build/armador.json`), not from a modules folder: a package's targets sit where its manifest puts
/// them.
public enum DocsPackageModules {
    /// The target kinds, as `dump-package` gives them, that build a module worth documenting.
    public static let documentedTypes: Set<String> = ["regular", "executable"]

    /// The line `docs` stops with in a Swift package unless it checks: the merged archive is built only
    /// for an app built with Tuist.
    public static let buildStopLine = "✗ docs builds the merged archive only for an app built with Tuist; "
        + "in a Swift package only docs --check runs."

    /// The scheme that doc-builds `target`: Xcode generates one per product, named after it, and one
    /// for the whole package, `<package>-Package`, which is the only one that builds a target no product
    /// names.
    public static func scheme(for target: GatheredPackageTarget, in package: GatheredPackage) -> String {
        package.products.contains(target.name) ? target.name : package.name + "-Package"
    }

    /// The package's documented modules in the manifest's order, each with the catalog among
    /// `catalogPaths` that lies in its own folder (a catalog in a nested target's folder is that
    /// target's).
    public static func modules(package: GatheredPackage, catalogPaths: [String]) -> [DocsPackageModule] {
        package.targets
            .filter { documentedTypes.contains($0.type) }
            .map { target in
                let catalog = catalogPaths.sorted(by: DocsCatalogs.order).first { package.target(containing: $0) == target }
                return DocsPackageModule(name: target.name,
                                         folder: target.path,
                                         scheme: scheme(for: target, in: package),
                                         catalog: catalog)
            }
    }

    /// The modules one check judges: the one `moduleFilter` names, whether or not it has a catalog, else
    /// every module that has one. Empty when the filter names no module of the package.
    public static func judged(_ modules: [DocsPackageModule], moduleFilter: String?) -> [DocsPackageModule] {
        guard let moduleFilter else {
            return modules.filter { $0.catalog != nil }
        }
        return modules.filter { $0.name == moduleFilter }
    }

    /// The line naming the modules a full check skips for want of a catalog; nil when every module has
    /// one. It changes no verdict: the rule only says the module keeps one.
    public static func uncataloguedLine(_ modules: [DocsPackageModule]) -> String? {
        let missing = modules.filter { $0.catalog == nil }.map(\.name)
        return missing.isEmpty ? nil : "– not checked, no catalog: \(missing.joined(separator: " "))"
    }

    /// The line a check stops with when `module` is not a documented target of the package.
    public static func unknownModuleLine(_ module: String) -> String {
        "✗ docs --check: \(module) is not a library or executable target of this package."
    }

    /// The catalogs in the folders of `package`'s documented targets, as paths relative to `root`,
    /// sorted; the same search as an app's (``DocsCatalogs``), from each target's folder.
    public static func catalogPaths(root: URL, package: GatheredPackage, fileManager: FileManager = .default) -> [String] {
        var found: [String] = []
        for target in package.targets where documentedTypes.contains(target.type) {
            DocsCatalogs.collect(target.path, root: root, depth: 1, fileManager: fileManager, into: &found)
        }
        return Array(Set(found)).sorted(by: DocsCatalogs.order)
    }
}
