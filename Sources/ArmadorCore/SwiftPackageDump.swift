//
//  SwiftPackageDump.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The part of `swift package dump-package`'s JSON armador reads: the package's name, its targets
/// (name, type, and the folder when `path:` sets one) and its products' names. Every other key is
/// ignored, so a newer toolchain that adds keys still decodes.
public struct SwiftPackageDump: Decodable, Equatable, Sendable {
    /// One target as the manifest declares it.
    public struct Target: Decodable, Equatable, Sendable {
        public let name: String
        /// `regular`, `executable`, `test`, `system`, `binary`, `plugin` or `macro`.
        public let type: String
        /// The folder `path:` sets, relative to the package root; nil for the default one.
        public let path: String?

        public init(name: String, type: String, path: String? = nil) {
            self.name = name
            self.type = type
            self.path = path
        }
    }

    /// One product; only its name is read, as its `type` is an object keyed by the product kind.
    public struct Product: Decodable, Equatable, Sendable {
        public let name: String

        public init(name: String) {
            self.name = name
        }
    }

    public let name: String
    public let targets: [Target]
    public let products: [Product]

    public init(name: String, targets: [Target], products: [Product] = []) {
        self.name = name
        self.targets = targets
        self.products = products
    }
}
