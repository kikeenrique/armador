//
//  ReleaseCore.Platform+ASCPlatform.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import BagbutikCore
import ReleaseCore

extension ReleaseCore.Platform {
    /// The App Store Connect API's platform. Internal, not private, only because it lives in its own
    /// file; `StatusCommand` is its caller.
    /// Nil for watchOS, whose builds App Store Connect files under the iOS app, and for tvOS, which `status`
    /// refuses.
    var ascPlatform: BagbutikCore.Platform? {
        switch self {
        case .iOS:
            .iOS
        case .macOS:
            .macOS
        case .visionOS:
            .visionOS
        case .watchOS,
             .tvOS:
            nil
        }
    }
}
