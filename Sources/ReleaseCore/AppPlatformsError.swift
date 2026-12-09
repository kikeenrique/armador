//
//  AppPlatformsError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// An `APP_PLATFORMS` value armador cannot read, or a platform asked for that the app does not ship on.
public enum AppPlatformsError: Error, Equatable, CustomStringConvertible {
    /// Separators with no platform name between them.
    case empty
    /// Names that are no platform armador knows, in the order they appear.
    case unknown([String])
    /// Platforms asked for that `APP_PLATFORMS` leaves out, with the ones it lists.
    case undeclared([Platform], declared: [Platform])

    public var description: String {
        let accepted = Platform.allCases.map(\.rawValue).joined(separator: " ")
        switch self {
        case .empty:
            return """
            \(AppPlatforms.variable) lists no platform; give one or more of: \(accepted), separated by spaces or \
            commas (unset means all of them). Fix it in mise.toml [env].
            """
        case let .unknown(names):
            let listed = names.map { "'\($0)'" }.joined(separator: ", ")
            return """
            \(AppPlatforms.variable) names an unknown platform: \(listed); accepted: \(accepted). \
            Fix it in mise.toml [env].
            """
        case let .undeclared(platforms, declared):
            let asked = platforms.map(\.rawValue).joined(separator: ", ")
            let listed = declared.map(\.rawValue).joined(separator: " ")
            return """
            Not a platform of the app: \(asked) (\(AppPlatforms.variable) = "\(listed)"). Add it to \
            \(AppPlatforms.variable) in mise.toml [env], or leave it out.
            """
        }
    }
}
