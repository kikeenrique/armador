//
//  BuildDestinationError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
