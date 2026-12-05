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
            no bundle id known for scheme '\(scheme)' — pass --bundle-id, or set \
            \(AppLocator.bundleIdentifierVariable(forScheme: scheme)) in mise.toml [env]
            """
        }
    }
}
