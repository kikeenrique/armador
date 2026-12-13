//
//  GatheredFacts+AppContext.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

extension GatheredFacts {
    /// The ``AppContext`` every command's defaults come from.
    public var appContext: AppContext {
        var platforms: [String: [Platform]] = [:]
        var bundleIdentifiers: [String: String] = [:]
        for name in schemeNames {
            guard let scheme = scheme(named: name) else {
                continue
            }
            platforms[name] = scheme.platforms
            bundleIdentifiers[name] = scheme.bundleIdentifier
        }
        return AppContext(name: defaultScheme,
                          tuistDirectory: tuistDirectory,
                          modulesDirectory: modulesDirectory,
                          appModule: defaultSchemeFacts?.appTarget ?? AppContext.placeholder.appModule,
                          schemePlatforms: platforms,
                          schemeBundleIdentifiers: bundleIdentifiers,
                          tasks: tasks,
                          organizationName: organizationName)
    }

    /// The folder holding the modules: the common parent of the module folders, a module folder being a
    /// source folder without its last component (`Projects/Kit/Sources` → `Projects/Kit`). Source
    /// folders with fewer than three components (`Sources`, `App/Sources`) name no module and are left
    /// out; with none left, ``AppContext/placeholder``'s folder.
    public var modulesDirectory: String {
        // swiftlint:disable:next discouraged_optional_collection - compactMap drops a nil (no module); an empty list would stay
        let parents = allTargets.flatMap(\.sourceFolders).compactMap { folder -> [Substring]? in
            let parts = folder.split(separator: "/")
            return parts.count >= 3 ? Array(parts.dropLast(2)) : nil
        }
        guard var common = parents.first else {
            return AppContext.placeholder.modulesDirectory
        }
        for parts in parents.dropFirst() {
            common = Array(zip(common, parts).prefix { $0 == $1 }.map(\.0))
        }
        return common.isEmpty ? AppContext.placeholder.modulesDirectory : common.joined(separator: "/")
    }
}
