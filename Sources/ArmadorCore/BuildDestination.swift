//
//  BuildDestination.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Resolves a platform's canonical build `-destination` from the environment. The values live in
//  mise.toml `[env]` (DEST_IOS / DEST_MACOS / DEST_VISIONOS — device + pinned runtime), so a
//  device/runtime bump still ripples from one line in mise.toml; this only reads them. Distinct from
//  `Platform.archiveDestination` (generic device destinations for archiving) — builds target the
//  canonical simulator / host Mac.
//

import Foundation
import ReleaseCore

public enum BuildDestinationError: Error, CustomStringConvertible, Equatable {
    case missing(variable: String)

    public var description: String {
        switch self {
        case let .missing(variable):
            """
            environment variable \(variable) is not set — it is defined in mise.toml [env]; \
            run through `mise run build …` (or export it for a direct invocation)
            """
        }
    }
}

public enum BuildDestination {
    /// The mise `[env]` variable holding a platform's build destination.
    public static func environmentVariable(for platform: Platform) -> String {
        switch platform {
        case .iOS:
            "DEST_IOS"
        case .macOS:
            "DEST_MACOS"
        case .visionOS:
            "DEST_VISIONOS"
        }
    }

    /// Resolve the `-destination` string for `platform`, throwing if the variable is absent or empty.
    public static func resolve(_ platform: Platform,
                               environment: [String: String] = ProcessInfo.processInfo.environment) throws -> String {
        let variable = environmentVariable(for: platform)
        guard let value = environment[variable], !value.isEmpty else {
            throw BuildDestinationError.missing(variable: variable)
        }
        return value
    }
}
