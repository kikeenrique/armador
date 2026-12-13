//
//  GatheredPackageTarget.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One target of a Swift package as `build/armador.json` records it: its name, its kind as
/// `dump-package` gives it, and its folder, repository-relative, resolved to SwiftPM's default when the
/// manifest sets none.
public struct GatheredPackageTarget: Codable, Equatable, Sendable {
    public let name: String
    /// `regular`, `executable`, `test`, … as `dump-package` gives it.
    public let type: String
    /// The target's folder, repository-relative, without a trailing slash.
    public let path: String

    /// Whether the target holds tests, which the category rules count as tests (``SwiftFileCategory``).
    public var isTest: Bool {
        type == "test"
    }

    public init(name: String, type: String, path: String) {
        self.name = name
        self.type = type
        self.path = path
    }

    /// The target of `dump`, its folder the one `path:` sets, else SwiftPM's default: `Tests/<name>`
    /// for a test target, `Plugins/<name>` for a plugin, `Sources/<name>` for every other kind.
    public init(_ dump: SwiftPackageDump.Target) {
        let declared = dump.path.flatMap { path -> String? in
            var trimmed = Substring(path)
            while trimmed.hasPrefix("./") {
                trimmed = trimmed.dropFirst(2)
            }
            while trimmed.hasSuffix("/") {
                trimmed = trimmed.dropLast()
            }
            return trimmed.isEmpty || trimmed == "." ? nil : String(trimmed)
        }
        let defaultFolder = switch dump.type {
        case "test":
            "Tests"
        case "plugin":
            "Plugins"
        default:
            "Sources"
        }
        self.init(name: dump.name, type: dump.type, path: declared ?? defaultFolder + "/" + dump.name)
    }

    /// Whether the repository-relative `path` lies in the target's folder.
    public func contains(_ path: String) -> Bool {
        path.hasPrefix(self.path + "/")
    }
}
