//
//  ShowcaseAppearance.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The system appearance `armador showcase` pins a simulator to before the run.
///
/// A device keeps whatever appearance it was last given, so without the pin a showcase run would
/// photograph light or dark by accident; light is the default and dark a deliberate `--appearance dark`.
/// Which canvases are pinned is ``ShowcaseDisplay/pinsAppearance``.
public enum ShowcaseAppearance: String, CaseIterable, Sendable {
    case light
    case dark

    /// The `simctl ui` arguments that set it on `udid`: `<udid> appearance <light|dark>`. The caller
    /// spells `simctl ui` itself, so armador's launch scan reads the program at the call site.
    public func simctlUIArguments(udid: String) -> [String] {
        [udid, "appearance", rawValue]
    }
}
