//
//  GatheredFacts+BundleIdentifiers.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension GatheredFacts {
    /// The Tuist products that install as their own bundle on a device: apps, app clips and extensions.
    static let installedProducts: Set<String> = [
        "app", "app_clip", "watch2_app", "app_extension", "watch2_extension", "tv_top_shelf_extension",
        "messages_extension", "sticker_pack_extension", "extension_kit_extension", "xpc", "system_extension"
    ]

    /// The bundle identifiers of what the scheme named `scheme` installs: its built apps and extensions,
    /// then every extension whose identifier sits under one of those apps' identifiers. Tuist's schemes
    /// list the app, not the extensions it embeds, and an embedded extension's identifier must start with
    /// its app's, so the prefix finds them. Empty for an unknown scheme or one that builds no app.
    public func installedBundleIdentifiers(ofScheme scheme: String) -> [String] {
        guard let facts = self.scheme(named: scheme) else {
            return []
        }
        let built = facts.targets.compactMap(target(named:)).filter { Self.installedProducts.contains($0.product) }
        var identifiers = built.compactMap(\.bundleId)
        let apps = built.filter(\.isApp).compactMap(\.bundleId)
        for target in allTargets where Self.installedProducts.contains(target.product) && !target.isApp {
            guard let identifier = target.bundleId, !identifiers.contains(identifier) else {
                continue
            }
            if apps.contains(where: { identifier.hasPrefix($0 + ".") }) {
                identifiers.append(identifier)
            }
        }
        return identifiers
    }
}
