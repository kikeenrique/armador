//
//  CodeStyleHeaderFormatter+NestedPackage.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension CodeStyleHeaderFormatter {
    /// The target of a file in a nested package, from the path's shape: `<package>/Sources/<Target>/…`
    /// or `<package>/Tests/<Target>/…` for a `<package>` in `nestedPackages`. An app's gathered facts hold
    /// nothing of a nested package, so its manifest is not read: SwiftPM's default layout names each
    /// target's folder after the target. A file directly in `Sources` or `Tests` has no target.
    static func nestedPackageTarget(components: [String], nestedPackages: [String]) -> String? {
        for package in nestedPackages {
            let packageComponents = package.split(separator: "/").map(String.init)
            let rest = components.dropFirst(packageComponents.count)
            guard Array(components.prefix(packageComponents.count)) == packageComponents,
                  rest.count >= 3,
                  let folder = rest.first,
                  folder == "Sources" || folder == "Tests" else {
                continue
            }
            return rest.dropFirst().first
        }
        return nil
    }
}
