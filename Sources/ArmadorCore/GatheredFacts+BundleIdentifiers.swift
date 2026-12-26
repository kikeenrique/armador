//
//  GatheredFacts+BundleIdentifiers.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

extension GatheredFacts {
    /// The Tuist products that install as their own bundle on a device: apps, app clips and extensions.
    static let installedProducts: Set<String> = [
        "app", "app_clip", "watch2_app", "app_extension", "watch2_extension", "tv_top_shelf_extension",
        "messages_extension", "sticker_pack_extension", "extension_kit_extension", "xpc", "system_extension"
    ]

    /// The suffix xcodebuild gives a UI-test bundle's identifier for the runner app it installs
    /// (`<target>-Runner.app`) to host that bundle.
    static let uiTestRunnerSuffix = ".xctrunner"

    /// Whether `target` installs on a device of `platform`: always when either is unknown.
    static func runs(_ target: GatheredTarget, on platform: Platform?) -> Bool {
        guard let platform, !target.platforms.isEmpty else {
            return true
        }
        return target.platforms.contains(platform.rawValue)
    }

    /// `values` in order, each once.
    static func unique(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        return values.filter { seen.insert($0).inserted }
    }

    /// The app targets the scheme named `scheme` builds that run on `platform`, in the scheme's order: what
    /// `run` and `shot` can launch there. A target whose platforms the facts do not give is kept, as in
    /// ``installedBundleIdentifiers(ofScheme:platform:)``. Empty for an unknown scheme or one that builds no
    /// such app.
    public func apps(ofScheme scheme: String, platform: Platform) -> [GatheredTarget] {
        (self.scheme(named: scheme)?.targets ?? [])
            .compactMap(target(named:))
            .filter { $0.isApp && Self.runs($0, on: platform) }
    }

    /// The bundle identifiers of what the scheme named `scheme` installs on a device of `platform` (any
    /// platform when nil), apps first, then extensions, then UI-test runners.
    ///
    /// - The scheme's built apps and extensions.
    /// - Every bundle embedded in one of those apps: Tuist's schemes list the app, not what it embeds, and
    ///   an embedded bundle's identifier must start with its app's, so the prefix finds it. An app under
    ///   the prefix counts as embedded only when it runs on none of its host's platforms (a watch app
    ///   inside its iOS app); one that shares a platform is a sibling product, not part of the install.
    /// - The runner xcodebuild installs for each UI-test target that a scheme building one of those apps
    ///   tests or builds: the UI-test bundle's identifier with `uiTestRunnerSuffix`.
    ///
    /// A target is kept only when it runs on `platform`; one whose platforms the facts do not give is
    /// kept. Empty for an unknown scheme or one that installs nothing.
    public func installedBundleIdentifiers(ofScheme scheme: String, platform: Platform? = nil) -> [String] {
        guard let facts = self.scheme(named: scheme) else {
            return []
        }
        let built = facts.targets.compactMap(target(named:)).filter { Self.installedProducts.contains($0.product) }
        let hosts = built.filter(\.isApp)
        var installed = built
        for target in allTargets where Self.installedProducts.contains(target.product) {
            guard let identifier = target.bundleId, !installed.contains(where: { $0.name == target.name }) else {
                continue
            }
            let embedding = hosts.filter { host in
                guard let hostIdentifier = host.bundleId, identifier.hasPrefix(hostIdentifier + ".") else {
                    return false
                }
                return !target.isApp || Set(target.platforms).isDisjoint(with: host.platforms)
            }
            if !embedding.isEmpty {
                installed.append(target)
            }
        }
        let onDevice = installed.filter { Self.runs($0, on: platform) }
        let apps = onDevice.filter(\.isApp).compactMap(\.bundleId)
        let extensions = onDevice.filter { !$0.isApp }.compactMap(\.bundleId)
        let runners = uiTestRunnerIdentifiers(scheme: scheme, apps: installed.filter(\.isApp), platform: platform)
        return Self.unique(apps + extensions + runners)
    }

    /// The runner identifiers of the UI-test targets paired with `apps`: those of `scheme` itself and of
    /// every scheme that builds one of the apps.
    func uiTestRunnerIdentifiers(scheme: String, apps: [GatheredTarget], platform: Platform?) -> [String] {
        let appNames = Set(apps.map(\.name))
        let pairing = allSchemes.filter { $0.name == scheme || !appNames.isDisjoint(with: $0.buildTargets) }
        let names = pairing.flatMap { $0.testTargets + $0.buildTargets }
        return Self.unique(names)
            .compactMap(target(named:))
            .filter { $0.product == "ui_tests" && Self.runs($0, on: platform) }
            .compactMap { $0.bundleId.map { $0 + Self.uiTestRunnerSuffix } }
    }
}
