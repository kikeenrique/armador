//
//  AutomaticProvisioning.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The xcodebuild arguments that let a device build sign with the team's automatic profiles, creating or
/// renewing them as needed: one composition for ``ArchiveInvocation`` and for
/// `armador build --allow-provisioning-updates` (``BuildInvocation/provisioningTeamID``), so the two
/// sign the same way.
public enum AutomaticProvisioning {
    /// `-allowProvisioningUpdates`, automatic signing, and the signing team. The team comes from
    /// `DEVELOPMENT_TEAM`, else the developer's armador file, never a literal; the echo shows its value as
    /// `[REDACTED]` (`CommandEchoRedaction`).
    public static func arguments(teamID: String) -> [String] {
        [
            "-allowProvisioningUpdates",
            "CODE_SIGN_STYLE=Automatic",
            "DEVELOPMENT_TEAM=\(teamID)"
        ]
    }
}
