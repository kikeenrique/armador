//
//  ReleaseCore.Platform+ASCPlatform.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import BagbutikCore
import ReleaseCore

extension ReleaseCore.Platform {
    /// The App Store Connect API's platform. Internal, not private, only because it lives in its own
    /// file; `StatusCommand` is its caller.
    var ascPlatform: BagbutikCore.Platform {
        switch self {
        case .iOS:
            .iOS
        case .macOS:
            .macOS
        case .visionOS:
            .visionOS
        }
    }
}
