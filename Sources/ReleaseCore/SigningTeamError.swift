//
//  SigningTeamError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// No signing team: `DEVELOPMENT_TEAM` and the developer's armador file name none (or only blank ones),
/// so nothing can be archived or exported.
public struct SigningTeamError: Error, Equatable, CustomStringConvertible {
    public init() {
    }

    public var description: String {
        """
        No signing team: archive and export need one. It is account-specific, so set `team` in the \
        developer's armador file, ~/.config/armador/config.toml ([general], or [app.<name>] for one app; \
        `armador config --init` writes the file), or \(SigningTeam.variable) in the environment, as on \
        CI in the service's variables.
        """
    }
}
