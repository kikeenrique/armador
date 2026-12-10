//
//  AppLocatorError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public enum AppLocatorError: Error, CustomStringConvertible, Equatable {
    case noBuiltProductsDir
    case noBundleIdentifier(scheme: String)

    public var description: String {
        switch self {
        case .noBuiltProductsDir:
            "xcodebuild -showBuildSettings returned no BUILT_PRODUCTS_DIR"
        case let .noBundleIdentifier(scheme):
            """
            no bundle id known for scheme '\(scheme)': it builds no app with a bundle id in \
            build/armador.json — pass --bundle-id, or run `mise run generate` after a manifest change
            """
        }
    }
}
