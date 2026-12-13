//
//  DeveloperSettingSource.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Where a resolved setting of the developer comes from
/// (``DeveloperConfig/resolve(_:environment:file:app:organizationName:)``).
public enum DeveloperSettingSource: Equatable, Sendable, CustomStringConvertible {
    /// The variable of the environment that overrides the file.
    case environment(String)
    /// The `[app.<name>]` table of the app armador works for.
    case appSection(String)
    /// The `[general]` table.
    case generalSection
    /// The `[armador]` table, for armador's own release values only.
    case armadorSection
    /// The app's Tuist `organizationName`, for the copyright owner only.
    case organizationName

    /// The source as `armador config` prints it.
    public var description: String {
        switch self {
        case let .environment(variable):
            "environment, \(variable)"
        case let .appSection(name):
            "app section, \(DeveloperConfigSection.app(name))"
        case .generalSection:
            "general section, [general]"
        case .armadorSection:
            "armador section, [armador]"
        case .organizationName:
            "the app's organizationName"
        }
    }
}
