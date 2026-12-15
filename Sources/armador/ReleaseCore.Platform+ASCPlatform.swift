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
    /// Nil for watchOS: App Store Connect files a watch app's builds under its iOS app.
    var ascPlatform: BagbutikCore.Platform? {
        switch self {
        case .iOS:
            .iOS
        case .macOS:
            .macOS
        case .visionOS:
            .visionOS
        case .watchOS:
            nil
        }
    }
}
