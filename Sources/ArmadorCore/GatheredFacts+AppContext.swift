//
//  GatheredFacts+AppContext.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

extension GatheredFacts {
    /// The `AppContext` every command's defaults come from.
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
                          projectSchemes: Set(projects.flatMap(\.schemes).map(\.name)).sorted(),
                          tasks: tasks,
                          organizationName: organizationName)
    }

    /// The folder holding the modules: the common parent of the module folders, a module folder being
    /// the folder that holds a source folder's kind folder, `Sources/` or a test kind's
    /// (`Projects/Kit/Sources` → `Projects/Kit`, `Apps/App/UITests/Shared` → `Apps/App`). A source
    /// folder whose module folder would sit at the root (`Sources`, `App/Sources`, a Swift package's
    /// `Package/Sources/<target>`) names no module and is left out; with none left,
    /// `AppContext.placeholder`'s folder.
    public var modulesDirectory: String {
        let parents = allTargets.flatMap(\.sourceFolders).compactMap(Self.modulesParent(ofSourceFolder:))
        guard var common = parents.first else {
            return AppContext.placeholder.modulesDirectory
        }
        for parts in parents.dropFirst() {
            common = Array(zip(common, parts).prefix { $0 == $1 }.map(\.0))
        }
        return common.isEmpty ? AppContext.placeholder.modulesDirectory : common.joined(separator: "/")
    }

    /// The components of the folder holding `folder`'s module folder; nil when `folder` has no kind
    /// folder below a module folder that sits under some folder.
    private static func modulesParent(ofSourceFolder folder: String) -> [Substring]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (no module) is not empty (the root)
        let kinds = Set(([TestTreeFiles.sourcesFolder] + TestKind.allCases.map(\.directory)).map { Substring($0) })
        let parts = folder.split(separator: "/")
        // The first kind folder from the third component on, so a module's own subfolder (`UITests/Shared`)
        // and a `Sources` at the top of a nested modules folder (`Sources/Modules/Kit/Sources`) both resolve.
        guard let kindIndex = parts.indices.first(where: { $0 >= 2 && kinds.contains(parts[$0]) }) else {
            return nil
        }
        return Array(parts.prefix(kindIndex - 1))
    }
}
