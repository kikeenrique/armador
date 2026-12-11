//
//  SigningTeamError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// `DEVELOPMENT_TEAM` is unset or blank, so nothing can be archived or exported.
public struct SigningTeamError: Error, Equatable, CustomStringConvertible {
    public init() {
    }

    public var description: String {
        """
        \(SigningTeam.variable) is not set: archive and export need the signing team. It is \
        account-specific, so set it once in the developer's own mise configuration \
        (~/.config/mise/config.toml [env]) or in the CI service's variables.
        """
    }
}
