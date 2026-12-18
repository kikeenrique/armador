//
//  DocsPackageModule.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One module `docs --check` knows in a Swift package: a target of the package that is neither a test
/// nor a plugin, the folder its own diagnostics are filed under, the scheme that doc-builds it, and its
/// catalog when it has one (``DocsPackageModules``).
public struct DocsPackageModule: Equatable, Sendable {
    /// The target's name, which is the module's.
    public let name: String
    /// The target's folder, repository-relative.
    public let folder: String
    /// The scheme Xcode generates that doc-builds the target.
    public let scheme: String
    /// The target's catalog, repository-relative; nil when it has none.
    public let catalog: String?

    public init(name: String, folder: String, scheme: String, catalog: String?) {
        self.name = name
        self.folder = folder
        self.scheme = scheme
        self.catalog = catalog
    }
}
