//
//  DeveloperSetting.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// A key of the developer's `config.toml` (``DeveloperConfig``) and the variable of the environment that
/// overrides it.
public enum DeveloperSetting: String, CaseIterable, Sendable {
    case team
    case copyrightOwner = "copyright_owner"
    case copyrightNotice = "copyright_notice"
    case signIdentity = "sign_identity"
    case notaryProfile = "notary_profile"

    /// The key as the file writes it.
    public var key: String {
        rawValue
    }

    /// The variable that wins over the file: CI has no file and sets the variables instead.
    public var variable: String {
        switch self {
        case .team:
            SigningTeam.variable
        case .copyrightOwner:
            "COPYRIGHT_OWNER"
        case .copyrightNotice:
            "COPYRIGHT_NOTICE"
        case .signIdentity:
            "ARMADOR_SIGN_IDENTITY"
        case .notaryProfile:
            "ARMADOR_NOTARY_PROFILE"
        }
    }

    /// Whether the key belongs in `[armador]` only: the release values serve armador's own release, not
    /// an app, so neither `[general]` nor an app's section holds them, and `[armador]` holds nothing else.
    public var isArmadorOnly: Bool {
        self == .signIdentity || self == .notaryProfile
    }

    /// Whether `armador config` prints only that the value is set: these are account-specific.
    public var isSecret: Bool {
        self == .team || self == .signIdentity || self == .notaryProfile
    }
}
