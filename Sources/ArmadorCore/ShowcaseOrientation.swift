//
//  ShowcaseOrientation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// The shape of the app's window on a showcase canvas: taller than wide, or wider than tall.
///
/// It names the INTERFACE's shape, not the device's physical pose: the iPhone Duo's inner display is
/// natively landscape, so its portrait canvas is the device turned until the inner display reports a
/// portrait interface.
public enum ShowcaseOrientation: String, CaseIterable, Sendable {
    case portrait
    case landscape

    /// The `Showcase.xctestplan` configuration that passes `-showcaseOrientation <rawValue>` to the
    /// flow; `armador showcase` selects it with `-only-test-configuration`.
    public var testPlanConfiguration: String {
        switch self {
        case .portrait:
            "Portrait"
        case .landscape:
            "Landscape"
        }
    }

    /// The `axe rotate` argument that turns a simulator to this interface orientation.
    public var axeRotation: String {
        rawValue
    }
}
