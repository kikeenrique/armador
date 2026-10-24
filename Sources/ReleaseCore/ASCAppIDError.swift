//
//  ASCAppIDError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Errors resolving the App Store Connect app id. `CustomStringConvertible` so the CLI prints a clean
/// message.
public enum ASCAppIDError: Error, Equatable, CustomStringConvertible {
    /// `ASC_APP_ID` is unset or blank.
    case missing

    public var description: String {
        switch self {
        case .missing:
            """
            ASC_APP_ID is not set. It is the app's Apple ID in App Store Connect (App Information › Apple ID) \
            and is account-specific, so the repo carries none: set ASC_APP_ID in the untracked .env.local, \
            or in the CI service's variables (see documentation/specs/testflight-delivery.md § Authentication).
            """
        }
    }
}
