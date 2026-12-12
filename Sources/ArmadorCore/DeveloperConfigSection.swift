//
//  DeveloperConfigSection.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A table of the developer's `config.toml` (``DeveloperConfig``): `[general]`, for every app,
/// `[app.<name>]`, for the app whose default scheme is `<name>`, or `[armador]`, for armador's own release.
public enum DeveloperConfigSection: Hashable, Sendable, CustomStringConvertible {
    case general
    case app(String)
    case armador

    /// The table's header as the file writes it; a name a bare key cannot hold is quoted.
    public var description: String {
        switch self {
        case .general:
            "[general]"
        case .armador:
            "[armador]"
        case let .app(name):
            DeveloperConfigFile.isBareKey(name) ? "[app.\(name)]" : "[app.\"\(DeveloperConfigFile.escaped(name))\"]"
        }
    }
}
