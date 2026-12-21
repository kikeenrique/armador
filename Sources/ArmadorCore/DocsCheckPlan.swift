//
//  DocsCheckPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What one `docs --check` judges in an app: its own modules, each through the workspace scheme named
/// after it, then the modules of the Swift packages nested in its repository, each through its package
/// (``DocsNestedPackage``).
public struct DocsCheckPlan: Equatable, Sendable {
    /// The app's own modules, in order.
    public let appModules: [String]
    /// The nested packages that hold a module to judge, each holding only those modules.
    public let packages: [DocsNestedPackage]

    /// Every module judged, by name: the app's, then each package's.
    public var moduleNames: [String] {
        appModules + packages.flatMap { $0.modules.map(\.name) }
    }

    /// The plan for `moduleFilter`: a module of a nested package goes through its package, any other name
    /// through the workspace. Without a filter, the app's `catalogModules` and every nested module that
    /// has a catalog (``DocsPackageModules/judged(_:moduleFilter:)``).
    public init(moduleFilter: String?, catalogModules: [String], nested: [DocsNestedPackage]) {
        let judged = nested.compactMap { package -> DocsNestedPackage? in
            let modules = DocsPackageModules.judged(package.modules, moduleFilter: moduleFilter)
            return modules.isEmpty ? nil : DocsNestedPackage(folder: package.folder, modules: modules)
        }
        guard let moduleFilter else {
            appModules = catalogModules
            packages = judged
            return
        }
        appModules = judged.isEmpty ? [moduleFilter] : []
        packages = judged
    }
}
